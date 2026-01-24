import http from '@ohos.net.http';
import { IForumService, Community, ForumSiteId, Thread, User, Comment, ThreadDetailResult } from '../model/Models';

export class HackerNewsService implements IForumService {
  id: string = ForumSiteId.HackerNews;
  name: string = 'Hacker News';
  logo: string | Resource = $r('app.media.ic_logo_hackernews');

  private baseURL = "https://hacker-news.firebaseio.com/v0";

  getWebURL(forThread: Thread): string {
    return `https://news.ycombinator.com/item?id=${forThread.id}`;
  }

  async fetchCategories(): Promise<Community[]> {
    return [
      new Community("topstories", "Top", "Top stories", "General", 0, 0),
      new Community("newstories", "New", "New stories", "General", 0, 0),
      new Community("beststories", "Best", "Best stories", "General", 0, 0),
      new Community("showstories", "Show", "Show HN", "General", 0, 0),
      new Community("askstories", "Ask", "Ask HN", "General", 0, 0),
      new Community("jobstories", "Jobs", "Jobs", "General", 0, 0)
    ];
  }

  async fetchCategoryThreads(community: Community, page: number): Promise<Thread[]> {
    if (page > 1) return []; // Firebase API doesn't support pagination easily like this

    const url = `${this.baseURL}/${community.id}.json`;
    console.info(`[HN] Fetching category: ${url}`);

    try {
      const response = await this.fetchJson(url) as number[];
      const topIds = response.slice(0, 20);
      
      const threadPromises = topIds.map(id => this.fetchItemAsThread(id, community));
      const results = await Promise.all(threadPromises);
      
      const threads: Thread[] = [];
      for (const t of results) {
        if (t) threads.push(t);
      }

      return threads;
    } catch (err) {
      console.error('[HN] Fetch threads failed', String(err));
      return [];
    }
  }

  private async fetchItemAsThread(id: number, community: Community): Promise<Thread | null> {
    const url = `${this.baseURL}/item/${id}.json`;
    try {
      const item = await this.fetchJson(url) as HNItem;
      const authorName = item.by || "unknown";
      const author = new User(authorName, authorName, "person.circle.fill", null);

      return new Thread(
        item.id.toString(),
        item.title || "No Title",
        item.text || (item.url || ""),
        author,
        community,
        this.calculateTime(item.time),
        item.score || 0,
        item.descendants || 0,
        false
      );
    } catch (e) {
      return null;
    }
  }

  async fetchThreadDetail(threadId: string, page: number): Promise<ThreadDetailResult> {
    if (page > 1) {
        // Mocking for now as kids are nested
        const dummyThread = new Thread(threadId, "", "", new User("", "", "", ""), new Community("", ""), "", 0, 0, false);
        return new ThreadDetailResult(dummyThread, [], 1);
    }

    const url = `${this.baseURL}/item/${threadId}.json`;
    console.info(`[HN] Fetching thread detail: ${url}`);

    try {
      const item = await this.fetchJson(url) as HNItem;
      const authorName = item.by || "unknown";
      const author = new User(authorName, authorName, "person.circle.fill", null);

      let content = item.text || "";
      if (item.url) {
        content += `\n\nLink: ${item.url}`;
      }
      content = this.cleanContent(content);

      const thread = new Thread(
        item.id.toString(),
        item.title || "No title",
        content,
        author,
        new Community("hackernews", "Hacker News"),
        this.calculateTime(item.time),
        item.score || 0,
        item.descendants || 0,
        false
      );

      const comments: Comment[] = [];
      if (item.kids) {
        const topKids = item.kids.slice(0, 20);
        const commentPromises = topKids.map(kidId => this.fetchItemAsComment(kidId));
        const results = await Promise.all(commentPromises);
        
        for (const c of results) {
          if (c) comments.push(c);
        }
      }

      return new ThreadDetailResult(thread, comments, 1);
    } catch (err) {
      console.error('[HN] Fetch detail failed', String(err));
      throw new Error(String(err));
    }
  }

  private async fetchItemAsComment(id: number): Promise<Comment | null> {
    const url = `${this.baseURL}/item/${id}.json`;
    try {
      const item = await this.fetchJson(url) as HNItem;
      if (!item.text || !item.by) return null;

      const author = new User(item.by, item.by, "person.circle", null);
      return new Comment(
        item.id.toString(),
        author,
        this.cleanContent(item.text),
        this.calculateTime(item.time),
        0,
        null
      );
    } catch (e) {
      return null;
    }
  }

  async postComment(threadId: string, content: string): Promise<boolean> {
    return false;
  }

  private async fetchJson(url: string): Promise<Object> {
    const httpRequest = http.createHttp();
    try {
      const response = await httpRequest.request(url, {
        method: http.RequestMethod.GET,
        header: {
          'Accept': 'application/json',
          'User-Agent': 'Mozilla/5.0 (iPhone; CPU iPhone OS 17_2 like Mac OS X) AppleWebKit/605.1.15 (KHTML, like Gecko) Version/17.2 Mobile/15E148 Safari/604.1'
        },
        expectDataType: http.HttpDataType.STRING,
        readTimeout: 30000,
        connectTimeout: 30000
      });
      
      if (response.responseCode !== 200) {
        throw new Error(`HTTP Error: ${response.responseCode}`);
      }
      return JSON.parse(response.result as string) as Object;
    } finally {
      httpRequest.destroy();
    }
  }

  private calculateTime(timestamp: number): string {
    const date = new Date(timestamp * 1000);
    const now = new Date();
    const diff = (now.getTime() - date.getTime()) / 1000;
    if (diff < 60) return "now";
    if (diff < 3600) return `${Math.floor(diff / 60)}m`;
    if (diff < 86400) return `${Math.floor(diff / 3600)}h`;
    return `${Math.floor(diff / 86400)}d`;
  }

  private cleanContent(html: string): string {
    let processed = html;
    processed = processed.replace(/<p>/gi, "\n\n")
                         .replace(/<pre><code>/gi, "\n```\n")
                         .replace(/<\/code><\/pre>/gi, "\n```\n")
                         .replace(/<i>/gi, "_")
                         .replace(/<\/i>/gi, "_");

    processed = processed.replace(/<a href="([^"]+)"[^>]*>([^<]+)<\/a>/gi, "$1");
    processed = processed.replace(/<[^>]+>/g, "");

    processed = processed.replace(/&quot;/g, "\"")
                         .replace(/&apos;/g, "'")
                         .replace(/&amp;/g, "&")
                         .replace(/&lt;/g, "<")
                         .replace(/&gt;/g, ">")
                         .replace(/&nbsp;/g, " ")
                         .replace(/&#x27;/g, "'")
                         .replace(/&#x2F;/g, "/")
                         .replace(/&#39;/g, "'")
                         .replace(/&#34;/g, "\"")
                         .replace(/&hellip;/g, "...");

    return processed.trim();
  }
}

interface HNItem {
  id: number;
  type?: string;
  by?: string;
  time: number;
  text?: string;
  url?: string;
  title?: string;
  score?: number;
  descendants?: number;
  kids?: number[];
}
