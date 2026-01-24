import { IForumService, Thread, ThreadDetailResult } from '../model/Models';
import { DatabaseManager } from '../database/DatabaseManager';
import connection from '@ohos.net.connection';

/**
 * PrefetchManager handles background downloading of thread details 
 * while the user is browsing the thread list.
 * This ensures clicking a thread feels instant as it's already in the local cache.
 * 
 * Parity with iOS:
 * - Debounced queueing (stops prefetching if user scrolls past quickly)
 * - Throttled sequential downloads (1 thread at a time with delay)
 * - Persists to DatabaseManager
 */
export class PrefetchManager {
    private static instance: PrefetchManager;
    private queue: Thread[] = [];
    private isProcessing: boolean = false;
    private pendingTasks: Map<string, number> = new Map(); // threadId -> timeoutHandle

    private constructor() {}

    public static getInstance(): PrefetchManager {
        if (!PrefetchManager.instance) {
            PrefetchManager.instance = new PrefetchManager();
        }
        return PrefetchManager.instance;
    }

    /**
     * Call when a ThreadRow appears in the list.
     * Enqueues the thread after a short debounce.
     */
    public async prefetch(thread: Thread, service: IForumService) {
        // 1. Skip if already cached
        const db = DatabaseManager.getInstance();
        const cached = await db.getThreadDetail(thread.id);
        if (cached) return;

        // 2. Debounce (400ms)
        this.cancelPrefetch(thread.id);
        
        const handle = setTimeout(async () => {
            // Check if we are already in queue
            if (!this.queue.find(t => t.id === thread.id)) {
                this.queue.push(thread);
                this.processQueue(service);
            }
            this.pendingTasks.delete(thread.id);
        }, 400);

        this.pendingTasks.set(thread.id, handle);
    }

    /**
     * Call when a ThreadRow disappears (scrolled past).
     * Cancels the pending debounce task.
     */
    public cancelPrefetch(threadId: string) {
        if (this.pendingTasks.has(threadId)) {
            clearTimeout(this.pendingTasks.get(threadId));
            this.pendingTasks.delete(threadId);
            console.info(`[Prefetch] Cancelled pending task for ${threadId}`);
        }
    }

    private async processQueue(service: IForumService) {
        if (this.isProcessing || this.queue.length === 0) return;
        this.isProcessing = true;

        while (this.queue.length > 0) {
            // Optional: WiFi check (System Capability)
            // if (!await this.isWiFi()) break;

            const thread = this.queue.shift();
            if (!thread) continue;

            try {
                console.info(`[Prefetch] Starting download for thread: ${thread.title}`);
                const result: ThreadDetailResult = await service.fetchThreadDetail(thread.id, 1);
                
                // Persist to DB
                await DatabaseManager.getInstance().saveThreadDetail(service.id, thread.community.id, thread.id, result);
                
                // Throttling: 1 second delay between downloads to be polite to forum
                await new Promise<void>(resolve => setTimeout(resolve, 1000));
            } catch (e) {
                console.warn(`[Prefetch] Failed for ${thread.id}`, e);
            }
        }

        this.isProcessing = false;
    }

    // Helper to check if on WiFi (Placeholder for real implementation if needed)
    private async isWiFi(): Promise<boolean> {
        return true; 
    }
}
