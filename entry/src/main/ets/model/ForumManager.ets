import { IForumService, ForumSiteId, Community, Thread, Comment, User, ThreadDetailResult } from './Models';
import { FourD4YService } from '../services/FourD4YService';
import { LinuxDoService } from '../services/LinuxDoService';
import { V2EXService } from '../services/V2EXService';
import { HackerNewsService } from '../services/HackerNewsService';
import { RSSService } from '../services/RSSService';

// Fallback Base Service for unimplemented sites
class BaseForumService implements IForumService {
  id: string;
  name: string;
  logo: string | Resource;

  constructor(id: string, name: string, logo: string | Resource) {
    this.id = id;
    this.name = name;
    this.logo = logo;
  }

  async fetchCategories(): Promise<Community[]> {
    return new Promise((resolve) => {
      setTimeout(() => {
        resolve([
          new Community('1', 'Mock Category', 'Placeholder')
        ]);
      }, 500);
    });
  }

  async fetchCategoryThreads(community: Community, page: number): Promise<Thread[]> {
    return [];
  }

  async fetchThreadDetail(threadId: string, page: number): Promise<ThreadDetailResult> {
    return new ThreadDetailResult(
        new Thread('0', 'Loading...', '', new User('0', 'User', '', ''), new Community('0', '', '', ''), '', 0, 0, false), 
        []
    );
  }

  async postComment(threadId: string, content: string): Promise<boolean> {
    return true;
  }

  async login(username: string, password: string): Promise<boolean> {
    return true;
  }
}

export class ForumManager {
  private static serviceCache: Map<string, IForumService> = new Map();
  
  static getAllServices(): IForumService[] {
    const services = [
      new FourD4YService(),           // Line 1, Column 1
      new RSSService(),               // Line 1, Column 2
      new HackerNewsService(),        // Line 2, Column 1
      new V2EXService(),              // Line 2, Column 2
      new LinuxDoService()            // Line 3, Column 1
    ];
    
    // Cache services by ID for quick lookup
    services.forEach(s => ForumManager.serviceCache.set(s.id, s));
    
    return services;
  }
  
  static getService(serviceId: string): IForumService | null {
    // Check cache first
    if (ForumManager.serviceCache.has(serviceId)) {
      return ForumManager.serviceCache.get(serviceId) || null;
    }
    
    // If not cached, initialize and find
    const services = ForumManager.getAllServices();
    return services.find(s => s.id === serviceId) || null;
  }
}
