import relationalStore from '@ohos.data.relationalStore';
import { EncryptionHelper } from '../utils/EncryptionHelper';
import { Thread, ThreadDetailResult, Community, BookmarkEntry } from '../model/Models';
import common from '@ohos.app.ability.common';

export class DatabaseManager {
  private static instance: DatabaseManager;
  private store: relationalStore.RdbStore | null = null;
  private readonly STORE_CONFIG: relationalStore.StoreConfig = {
    name: 'Feedflow.db',
    securityLevel: relationalStore.SecurityLevel.S1
  };
  private initPromise: Promise<void> | null = null;

  private constructor() {}

  public static getInstance(): DatabaseManager {
    if (!DatabaseManager.instance) {
      DatabaseManager.instance = new DatabaseManager();
    }
    return DatabaseManager.instance;
  }

  public async init(context: common.UIAbilityContext): Promise<void> {
    if (this.initPromise) return this.initPromise;
    
    this.initPromise = (async () => {
      try {
        this.store = await relationalStore.getRdbStore(context, this.STORE_CONFIG);
        await this.createTables();
        // Init Cache Layer (if needed)
      } catch (err) {
        console.error('DatabaseManager init failed:', err);
        throw new Error(String(err));
      }
    })();
    
    return this.initPromise;
  }

  private async createTables() {
    if (!this.store) return;

    const createSettings = `CREATE TABLE IF NOT EXISTS settings (
      key TEXT PRIMARY KEY,
      value TEXT
    )`;
    await this.store.executeSql(createSettings);

    const createCookies = `CREATE TABLE IF NOT EXISTS cookies (
      siteId TEXT PRIMARY KEY,
      value TEXT
    )`;
    await this.store.executeSql(createCookies);

    const createCachedThreads = `CREATE TABLE IF NOT EXISTS cached_threads (
      service_id TEXT,
      community_id TEXT,
      thread_data TEXT,
      timestamp INTEGER,
      PRIMARY KEY (service_id, community_id)
    )`;
    await this.store.executeSql(createCachedThreads);
    
    const createCachedThreadDetails = `CREATE TABLE IF NOT EXISTS cached_thread_details (
      thread_id TEXT PRIMARY KEY,
      service_id TEXT,
      community_id TEXT,
      data TEXT,
      timestamp INTEGER
    )`;
    await this.store.executeSql(createCachedThreadDetails);

    const createCachedCommunities = `CREATE TABLE IF NOT EXISTS cached_communities (
      site_id TEXT PRIMARY KEY,
      data TEXT,
      timestamp INTEGER
    )`;
    await this.store.executeSql(createCachedCommunities);
    
    // Bookmarks table - stores bookmarked threads with full data for offline access
    const createBookmarks = `CREATE TABLE IF NOT EXISTS bookmarks (
      id TEXT PRIMARY KEY,
      service_id TEXT,
      thread_data TEXT,
      timestamp INTEGER
    )`;
    await this.store.executeSql(createBookmarks);

    // AI Summaries table
    const createSummaries = `CREATE TABLE IF NOT EXISTS summaries (
      thread_id TEXT PRIMARY KEY,
      summary TEXT,
      timestamp INTEGER
    )`;
    await this.store.executeSql(createSummaries);
  }
  
  // MARK: - AI Summaries
  public async saveSummary(threadId: string, summary: string): Promise<void> {
    if (!this.store) return;
    try {
      await this.store.executeSql('INSERT OR REPLACE INTO summaries (thread_id, summary, timestamp) VALUES (?, ?, ?)',
        [threadId, summary, new Date().getTime()]);
    } catch (e) {
      console.error('saveSummary failed', e);
    }
  }

  public async getSummary(threadId: string): Promise<string | null> {
    if (!this.store) return null;
    try {
      let resultSet = await this.store.querySql('SELECT summary FROM summaries WHERE thread_id = ?', [threadId]);
      if (resultSet.goToFirstRow()) {
        const val = resultSet.getString(resultSet.getColumnIndex('summary'));
        resultSet.close();
        return val;
      }
      resultSet.close();
      return null;
    } catch (e) {
      console.error('getSummary failed', e);
      return null;
    }
  }

  // MARK: - Settings
  public async saveSetting(key: string, value: string): Promise<void> {
    if (!this.store) return;
    try {
      await this.store.executeSql('INSERT OR REPLACE INTO settings (key, value) VALUES (?, ?)', [key, value]);
    } catch (e) {
      console.error(`saveSetting failed for ${key}:`, e);
    }
  }

  public async getSetting(key: string): Promise<string | null> {
    if (!this.store) return null;
    try {
      let resultSet = await this.store.querySql('SELECT value FROM settings WHERE key = ?', [key]);
      if (resultSet.goToFirstRow()) {
        const val = resultSet.getString(resultSet.getColumnIndex('value'));
        resultSet.close();
        return val;
      }
      resultSet.close();
      return null;
    } catch (e) {
      console.error(`getSetting failed for ${key}:`, e);
      return null;
    }
  }

  public async saveThreadDetail(serviceId: string, communityId: string, threadId: string, data: ThreadDetailResult): Promise<void> {
    if (!this.store) return;
    try {
      const json = JSON.stringify(data);
      const timestamp = new Date().getTime();
      await this.store.executeSql('INSERT OR REPLACE INTO cached_thread_details (thread_id, service_id, community_id, data, timestamp) VALUES (?, ?, ?, ?, ?)',
          [threadId, serviceId, communityId, json, timestamp]);
    } catch (e) {
      console.error('saveThreadDetail failed', e);
    }
  }

  public async getPrefetchedThreads(serviceId: string, communityId: string): Promise<Thread[]> {
    if (!this.store) return [];
    const threads: Thread[] = [];
    try {
      let resultSet = await this.store.querySql('SELECT data FROM cached_thread_details WHERE service_id = ? AND community_id = ? ORDER BY timestamp DESC', [serviceId, communityId]);
      while (resultSet.goToNextRow()) {
        const json = resultSet.getString(resultSet.getColumnIndex('data'));
        const detail = JSON.parse(json) as ThreadDetailResult;
        if (detail && detail.thread) {
          threads.push(detail.thread);
        }
      }
      resultSet.close();
    } catch (e) {
        console.error('getPrefetchedThreads failed', e);
    }
    return threads;
  }

  public async getThreadDetail(threadId: string): Promise<ThreadDetailResult | null> {
    if (!this.store) return null;
    try {
      let resultSet = await this.store.querySql('SELECT data FROM cached_thread_details WHERE thread_id = ?', [threadId]);
      if (resultSet.goToFirstRow()) {
        const json = resultSet.getString(resultSet.getColumnIndex('data'));
        resultSet.close();
        return JSON.parse(json) as ThreadDetailResult;
      }
      resultSet.close();
    } catch (e) {
      console.error('getThreadDetail failed', e);
    }
    return null;
  }

  public async saveCommunities(siteId: string, communities: Community[]): Promise<void> {
    if (!this.store) return;
    try {
      const data = JSON.stringify(communities);
      const timestamp = new Date().getTime();
      await this.store.executeSql('INSERT OR REPLACE INTO cached_communities (site_id, data, timestamp) VALUES (?, ?, ?)',
          [siteId, data, timestamp]);
    } catch (e) {
      console.error('saveCommunities failed', e);
    }
  }

  public async getCommunities(siteId: string): Promise<Community[] | null> {
    if (!this.store) return null;
    try {
      let resultSet = await this.store.querySql('SELECT data FROM cached_communities WHERE site_id = ?', [siteId]);
      if (resultSet.goToFirstRow()) {
        const json = resultSet.getString(resultSet.getColumnIndex('data'));
        resultSet.close();
        return JSON.parse(json) as Community[];
      }
      resultSet.close();
    } catch (e) {
      console.error('getCommunities failed', e);
    }
    return null;
  }

  private async ensureInit() {
    if (this.store) return;
    // Context must be provided via init() at app startup.
    // If not, this will throw or return based on use case.
    // But ideally, init() is called once in Ability.
  }



  public async saveCookies(siteId: string, cookies: string): Promise<void> {
    if (!this.store) await this.initPromise;
    if (!this.store) return;
    
    try {
      console.info(`[Database] saveCookies called for ${siteId}, length: ${cookies.length}`);
      console.info(`[Database] Cookie preview: ${cookies.substring(0, 200)}...`);
      await this.store.executeSql('INSERT OR REPLACE INTO cookies (siteId, value) VALUES (?, ?)', [siteId, cookies]);
      console.info(`[Database] saveCookies SUCCESS for ${siteId}`);
    } catch (err) {
      console.error(`[Database] saveCookies FAILED for ${siteId}:`, err);
    }
  }

  public async getCookies(siteId: string): Promise<string> {
    if (!this.store) await this.initPromise;
    if (!this.store) {
      console.warn(`[Database] getCookies: store not initialized for ${siteId}`);
      return '';
    }
    
    try {
      let resultSet = await this.store.querySql('SELECT value FROM cookies WHERE siteId = ?', [siteId]);
      if (resultSet.goToFirstRow()) {
        let val = resultSet.getString(resultSet.getColumnIndex('value'));
        resultSet.close();
        console.info(`[Database] getCookies SUCCESS for ${siteId}, length: ${val.length}`);
        console.info(`[Database] Cookie preview: ${val.substring(0, 150)}...`);
        return val;
      }
      resultSet.close();
      console.warn(`[Database] getCookies: No cookies found for ${siteId}`);
      return '';
    } catch (err) {
      console.error(`[Database] getCookies FAILED for ${siteId}:`, err);
      return '';
    }
  }

  public async saveCredentials(siteId: string, username: string, pass: string): Promise<void> {
    const helper = EncryptionHelper.getInstance();

    const encUser = await helper.encrypt(username);
    const encPass = await helper.encrypt(pass);

    if (encUser && encPass) {
        await this.saveSetting(`login_${siteId}_username`, encUser);
        await this.saveSetting(`login_${siteId}_password`, encPass);
        console.info(`[Database] Saved credentials for ${siteId}`);
    } else {
        console.error(`[Database] Encryption failed for ${siteId}`);
    }
  }

  // MARK: - Bookmarks
  public async addBookmark(thread: Thread, serviceId: string): Promise<void> {
    if (!this.store) return;
    try {
        const threadData = JSON.stringify(thread);
        await this.store.executeSql('INSERT OR REPLACE INTO bookmarks (id, service_id, thread_data, timestamp) VALUES (?, ?, ?, ?)',
            [thread.id, serviceId, threadData, new Date().getTime()]);
        console.info(`[Database] Bookmark added: ${thread.id}`);
    } catch (e) {
        console.error('addBookmark failed', e);
    }
  }

  public async removeBookmark(threadId: string): Promise<void> {
    if (!this.store) return;
    try {
        await this.store.executeSql('DELETE FROM bookmarks WHERE id = ?', [threadId]);
        console.info(`[Database] Bookmark removed: ${threadId}`);
    } catch (e) {
        console.error('removeBookmark failed', e);
    }
  }

  public async isBookmarked(threadId: string): Promise<boolean> {
    if (!this.store) return false;
    try {
        let resultSet = await this.store.querySql('SELECT id FROM bookmarks WHERE id = ?', [threadId]);
        const exists = resultSet.goToFirstRow();
        resultSet.close();
        return exists;
    } catch (e) {
        return false;
    }
  }
  
  // Get all bookmarked threads with their service IDs
  public async getBookmarkedThreads(): Promise<BookmarkEntry[]> {
    if (!this.store) return [];
    try {
        let resultSet = await this.store.querySql(
          'SELECT thread_data, service_id FROM bookmarks ORDER BY timestamp DESC', 
          []
        );
        const bookmarks: BookmarkEntry[] = [];
        while (resultSet.goToNextRow()) {
            const threadData = resultSet.getString(resultSet.getColumnIndex('thread_data'));
            const serviceId = resultSet.getString(resultSet.getColumnIndex('service_id'));
            if (threadData) {
                const thread = JSON.parse(threadData) as Thread;
                const entry: BookmarkEntry = { thread: thread, serviceId: serviceId };
                bookmarks.push(entry);
            }
        }
        resultSet.close();
        console.info(`[Database] Loaded ${bookmarks.length} bookmarks`);
        return bookmarks;
    } catch (e) {
        console.error('getBookmarkedThreads failed', e);
        return [];
    }
  }

  public async saveCachedThreads(serviceId: string, communityId: string, threads: Thread[]): Promise<void> {
    if (!this.store) return;

    try {
      const threadData = JSON.stringify(threads);
      const timestamp = new Date().getTime();
      await this.store.executeSql(
        'INSERT OR REPLACE INTO cached_threads (service_id, community_id, thread_data, timestamp) VALUES (?, ?, ?, ?)',
        [serviceId, communityId, threadData, timestamp]
      );
      console.info(`[Database] Cached threads for service ${serviceId}, community ${communityId}`);
    } catch (err) {
      console.error('saveCachedThreads failed:', err);
    }
  }

  public async getCachedThreads(serviceId: string, communityId: string): Promise<Thread[] | null> {
    if (!this.store) return null;

    try {
      let resultSet = await this.store.querySql(
        'SELECT thread_data FROM cached_threads WHERE service_id = ? AND community_id = ?',
        [serviceId, communityId]
      );
      if (resultSet.goToFirstRow()) {
        const data = resultSet.getString(resultSet.getColumnIndex('thread_data'));
        resultSet.close();
        if (data) {
          return JSON.parse(data) as Thread[];
        }
      }
      resultSet.close();
      return null;
    } catch (err) {
      console.error('getCachedThreads failed:', err);
      return null;
    }
  }
}
