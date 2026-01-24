import http from '@ohos.net.http';
import { IForumService, Community, ForumSiteId, Thread, User, Comment, ThreadDetailResult } from '../model/Models';
import { DatabaseManager } from '../database/DatabaseManager';

export class LinuxDoService implements IForumService {
  id: string = ForumSiteId.LinuxDo;
  name: string = 'Linux.do';
  logo: string | Resource = 'https://linux.do/uploads/default/original/4X/c/c/d/ccd8c210609d498cbeb3d5201d4c259348447562.png';

  private baseURL = "https://linux.do";
  // Request deduplication: Map of URL -> Promise to prevent concurrent requests to the same endpoint
  private requestCache: Map<string, Promise<Object>> = new Map();

  async fetchCategories(): Promise<Community[]> {
    const url = `${this.baseURL}/categories.json`;
    console.info(`[LinuxDo] Fetching Categories: ${url}`);

    try {
      const result = await this.fetchJson(url);
      const response = result as LinuxDoCategoriesResponse;
      
      const list = response.category_list.categories.map(cat => new Community(
        cat.id.toString(),
        cat.name,
        cat.description || "",
        "General",
        cat.topic_count || 0,
        Math.floor(Math.random() * 500) + 10
      ));

      if (list.length === 0) {
          list.push(new Community("0", "Latest Topics", "Recent forum activity", "General", 0, 100));
      }
      return list;
    } catch (err) {
      console.error('[LinuxDo] Fetch Categories Failed', String(err));
      // Return a basic fallback so the screen isn't empty
      return [new Community("0", "Latest Topics", "Recent forum activity", "General", 0, 100)];
    }
  }

  async fetchCategoryThreads(community: Community, page: number): Promise<Thread[]> {
    let baseUrl = `${this.baseURL}/c/${community.id}.json`;
    if (community.id === "0") {
        baseUrl = `${this.baseURL}/latest.json`;
    }
    
    // Cloudflare/Discourse parity: don't send page=0 for first page
    const url = page > 1 ? `${baseUrl}?page=${page - 1}` : baseUrl;
    console.info(`[LinuxDo] Fetching Threads: ${url}`);

    try {
      const result = await this.fetchJson(url);
      const response = result as LinuxDoLatestResponse;
      const threads: Thread[] = [];
      
      console.info(`[LinuxDo] Response received, users: ${response.users?.length || 0}, topics: ${response.topic_list?.topics?.length || 0}`);
      
      const userMap = new Map<number, LinuxDoUser>();
      if (response.users) {
        response.users.forEach(u => userMap.set(u.id, u));
      }

      if (response.topic_list && response.topic_list.topics) {
          response.topic_list.topics.forEach(t => {
            // Find Original Poster
            const opInfo = t.posters.find(p => p.description.indexOf("Original Poster") !== -1) || t.posters[0];
            const user = userMap.get(opInfo.user_id);
            
            const avatarURL = (user?.avatar_template || "/user_avatar/linux.do/system/{size}/1.png")
              .replace("{size}", "64");
            const fullAvatarURL = avatarURL.startsWith("http") ? avatarURL : `${this.baseURL}${avatarURL}`;

            const threadAuthor = new User(
              (user?.id || 0).toString(),
              user?.username || "Unknown",
              fullAvatarURL,
              null
            );

            threads.push(new Thread(
              t.id.toString(),
              t.title,
              t.fancy_title || "",
              threadAuthor,
              community,
              this.calculateTime(t.created_at),
              t.like_count || 0,
              t.posts_count - 1,
              false,
              t.tags
            ));
          });
      }

      console.info(`[LinuxDo] Parsed ${threads.length} threads`);
      return threads;
    } catch (err) {
      console.error('[LinuxDo] Fetch Threads Failed', String(err));
      return [];
    }
  }

  async fetchThreadDetail(threadId: string, page: number): Promise<ThreadDetailResult> {
    const baseUrl = `${this.baseURL}/t/${threadId}.json`;
    const url = page > 1 ? `${baseUrl}?page=${page}` : baseUrl;
    console.info(`[LinuxDo] Fetching Detail: ${url}`);

    try {
      const result = await this.fetchJson(url);
      const response = result as LinuxDoThreadDetailResponse;
      const posts = response.post_stream.posts;
      if (posts.length === 0) throw new Error("Empty thread");

      const first = posts[0];
      const opAvatar = first.avatar_template.replace("{size}", "64");
      const opFullAvatar = opAvatar.startsWith("http") ? opAvatar : `${this.baseURL}${opAvatar}`;
      const opUser = new User(
        (first.user_id || 0).toString(),
        first.username,
        opFullAvatar,
        first.primary_group_name || (first.admin ? "Admin" : (first.moderator ? "Mod" : null))
      );

      const mainThread = new Thread(
        response.id.toString(),
        response.title,
        this.cleanContent(first.cooked),
        opUser,
        new Community("0", "", "", "", 0, 0),
        this.calculateTime(first.created_at),
        Math.floor(first.score || 0),
        posts.length - 1,
        false,
        response.tags
      );

      const comments: Comment[] = posts.slice(1).map(p => {
        const cavatar = p.avatar_template.replace("{size}", "64");
        const cfullAvatar = cavatar.startsWith("http") ? cavatar : `${this.baseURL}${cavatar}`;
        const cuser = new User(
          (p.user_id || 0).toString(),
          p.username,
          cfullAvatar,
          p.primary_group_name
        );

        return new Comment(
          p.id.toString(),
          cuser,
          this.cleanContent(p.cooked),
          this.calculateTime(p.created_at),
          Math.floor(p.score || 0),
          null
        );
      });

      return new ThreadDetailResult(mainThread, comments, 1);
    } catch (err) {
      console.error('[LinuxDo] Fetch Detail Failed', String(err));
      throw new Error(String(err));
    }
  }

  async login(username: string, password: string): Promise<boolean> {
    try {
      const communities = await this.fetchCategories();
      return communities.length > 0;
    } catch (e) {
      console.error('[LinuxDo] Login/Connectivity check failed', String(e));
      return false;
    }
  }

  async postComment(threadId: string, content: string, parentId?: string): Promise<boolean> {
    // Requires API Key or Session for Linux.do, usually handled via browser but parity implies implementation.
    return false;
  }

  private async fetchJson(url: string): Promise<Object> {
    // Check if this URL is already being fetched
    if (this.requestCache.has(url)) {
      console.info(`[LinuxDo] Skipping duplicate request for ${url}, using existing promise`);
      return this.requestCache.get(url)!;
    }

    // Create the promise for this request
    const requestPromise = this.performFetchJson(url);

    // Cache the promise
    this.requestCache.set(url, requestPromise);

    // Clean up the cache entry when the promise settles
    requestPromise
      .then(() => {
        this.requestCache.delete(url);
      })
      .catch(() => {
        this.requestCache.delete(url);
      });

    return requestPromise;
  }

  private async performFetchJson(url: string): Promise<Object> {
    const httpRequest = http.createHttp();
    try {
      const cookies: string = await DatabaseManager.getInstance().getCookies(this.id);
      console.info(`[LinuxDo] fetchJson using cookies: ${cookies.length > 0 ? cookies.substring(0, 100) + '...' : '(none)'}`);

      const headers: Record<string, string> = {
        // 'User-Agent': 'Mozilla/5.0 (Macintosh; Intel Mac OS X 14_2) AppleWebKit/605.1.15 (KHTML, like Gecko) Version/17.2 Safari/605.1.15',
        'User-Agent': 'Mozilla/5.0 (iPhone; CPU iPhone OS 17_0 like Mac OS X) AppleWebKit/605.1.15 (KHTML, like Gecko) Mobile/15E148',
        'Accept': 'application/json, text/plain, */*',
        'Accept-Language': 'zh-CN,zh;q=0.9,en-US;q=0.8',
        'Referer': 'https://linux.do/',
        'Host': 'linux.do',
        'X-Requested-With': 'XMLHttpRequest'
      };

      if (cookies && cookies.length > 0) {
        headers['Cookie'] = cookies;
        console.info(`[LinuxDo] Cookie header SET`);
      } else {
        console.warn(`[LinuxDo] No cookies available - Cloudflare may block this request`);
      }

      const response = await httpRequest.request(url, {
        method: http.RequestMethod.GET,
        header: headers,
        expectDataType: http.HttpDataType.STRING,
        readTimeout: 30000,
        connectTimeout: 30000
      });
      
      const resultStr = response.result as string;

      if (response.responseCode !== 200) {
          console.error(`[LinuxDo] Error response (${response.responseCode}) for ${url}`);
          if (resultStr && resultStr.length > 0) {
              console.error(`[LinuxDo] Body snippet: ${resultStr.substring(0, 300)}`);
          }
          
          if (response.responseCode === 403) {
              throw new Error("CLOUDFLARE_BLOCKED");
          }
          throw new Error(`HTTP Error: ${response.responseCode}`);
      }

      return JSON.parse(resultStr) as Object;
    } catch (err) {
      console.error(`[LinuxDo] fetchJson exception for ${url}`, String(err));
      throw new Error(String(err));
    } finally {
      httpRequest.destroy();
    }
  }

  private cleanContent(html: string): string {
    let processed = html;

    // Remove avatars and icons
    processed = processed.replace(/<img[^>]*class="[^"]*avatar[^"]*"[^>]*>/gi, "");
    processed = processed.replace(/<img[^>]*class="[^"]*site-icon[^"]*"[^>]*>/gi, "");
    processed = processed.replace(/<span class="(informations|filename|meta)"[^>]*>.*?<\/span>/gi, "");

    // Handle emojis
    processed = processed.replace(/<img[^>]*class="[^"]*emoji[^"]*"[^>]*alt="([^"]+)"[^>]*>/gi, "$1");

    // Standard Image parsing for full-screen viewer support (Parity with iOS/4D4Y fix)
    processed = processed.replace(/<img[^>]+src="([^">]+)"[^>]*>/gi, (match: string, src: string) => {
        if (src.indexOf("emoji") !== -1 || src.indexOf("avatar") !== -1) return "";
        const fullSrc = src.startsWith("http") ? src : `${this.baseURL}${src}`;
        return `\n[IMAGE:${fullSrc}]\n`;
    });

    processed = processed.replace(/<br>/gi, "\n").replace(/<\/p>/gi, "\n\n").replace(/<[^>]+>/g, "");
    
    // Decode Entities
    processed = processed
        .replace(/&lt;/g, "<").replace(/&gt;/g, ">").replace(/&amp;/g, "&")
        .replace(/&quot;/g, "\"").replace(/&apos;/g, "'").replace(/&#39;/g, "'")
        .replace(/&nbsp;/g, " ").replace(/&hellip;/g, "...");

    return processed.trim();
  }

  private calculateTime(dateStr: string): string {
    const date = new Date(dateStr);
    const now = new Date();
    const diff = (now.getTime() - date.getTime()) / 1000;
    if (diff < 60) return "now";
    if (diff < 3600) return `${Math.floor(diff / 60)}m`;
    if (diff < 86400) return `${Math.floor(diff / 3600)}h`;
    return `${Math.floor(diff / 86400)}d`;
  }
}

// Interfaces for Discourse JSON - Flattened for ArkTS Parity
interface LinuxDoCategory {
  id: number;
  name: string;
  description?: string;
  topic_count?: number;
}

interface LinuxDoCategoryList {
  categories: LinuxDoCategory[];
}

interface LinuxDoCategoriesResponse {
  category_list: LinuxDoCategoryList;
}

interface LinuxDoPoster {
  user_id: number;
  description: string;
}

interface LinuxDoTopic {
  id: number;
  title: string;
  fancy_title?: string;
  posts_count: number;
  like_count?: number;
  created_at: string;
  tags?: string[];
  posters: LinuxDoPoster[];
}

interface LinuxDoTopicList {
  topics: LinuxDoTopic[];
}

interface LinuxDoLatestResponse {
  users?: LinuxDoUser[];
  topic_list: LinuxDoTopicList;
}

interface LinuxDoUser {
  id: number;
  username: string;
  avatar_template: string;
}

interface LinuxDoPost {
  id: number;
  user_id: number;
  username: string;
  avatar_template: string;
  cooked: string;
  created_at: string;
  primary_group_name?: string;
  admin?: boolean;
  moderator?: boolean;
  score?: number;
}

interface LinuxDoPostStream {
  posts: LinuxDoPost[];
}

interface LinuxDoThreadDetailResponse {
  id: number;
  title: string;
  tags?: string[];
  post_stream: LinuxDoPostStream;
}
