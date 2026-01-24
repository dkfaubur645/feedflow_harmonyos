import http from '@ohos.net.http';
import { IForumService, Community, ForumSiteId, Thread, User, Comment, ThreadDetailResult } from '../model/Models';
import { DatabaseManager } from '../database/DatabaseManager';

export class V2EXService implements IForumService {
  id: string = ForumSiteId.V2EX;
  name: string = 'V2EX';
  logo: string | Resource = $r('app.media.ic_logo_v2ex');

  private baseURL = "https://v2ex.com";

  getWebURL(forThread: Thread): string {
    return `${this.baseURL}/t/${forThread.id}`;
  }

  async fetchCategories(): Promise<Community[]> {
    const tabs = [
      ["tech", "技术"],
      ["creative", "创意"],
      ["play", "好玩"],
      ["apple", "Apple"],
      ["jobs", "酷工作"],
      ["deals", "交易"],
      ["city", "城市"],
      ["qna", "问与答"],
      ["hot", "最热"],
      ["all", "全部"],
      ["r2", "R2"],
      ["xna", "XNA"],
      ["planet", "Planet"]
    ];

    return tabs.map(t => new Community(t[0], t[1], "", "Tab", 0, 0));
  }

  async fetchCategoryThreads(community: Community, page: number): Promise<Thread[]> {
    if (page > 1) return []; // Tabs only have 1 page typically

    const url = `${this.baseURL}/?tab=${community.id}`;
    console.info(`[V2EX] Fetching threads: ${url}`);

    try {
      const html = await this.fetchHtml(url);
      const threads: Thread[] = [];

      console.info(`[V2EX] Received HTML length: ${html.length}`);

      // Split into cell items
      const cells = html.split('class="cell item"');
      console.info(`[V2EX] Found ${cells.length - 1} potential cells`);
      
      if (cells.length <= 1) {
        // Try alternative split
        const altCells = html.split('<div class="item_title">');
        console.info(`[V2EX] Alternative parsing found ${altCells.length - 1} items`);
        
        // Parse with alternative method
        const altItemRegex = /<a href="\/t\/(\d+)[^"]*"[^>]*>([^<]+)<\/a>/;
        for (let i = 1; i < altCells.length; i++) {
          const cell = altCells[i];
          const match = cell.match(altItemRegex);
          if (match) {
            const id = match[1];
            const title = match[2].replace(/&amp;/g, "&").replace(/&lt;/g, "<").replace(/&gt;/g, ">");
            const author = new User("V2EX", "V2EX User", "person.circle", null);
            threads.push(new Thread(id, title, "", author, community, "", 0, 0, false));
          }
        }
        
        if (threads.length > 0) {
          console.info(`[V2EX] Alternative parsing returned ${threads.length} threads`);
          return threads;
        }
        
        // Last resort: look for any topic links
        const globalPattern = /href="\/t\/(\d+)[^"]*"[^>]*>([^<]+)<\/a>/g;
        let globalMatch: RegExpExecArray | null;
        const seen = new Set<string>();
        while ((globalMatch = globalPattern.exec(html)) !== null) {
          const id = globalMatch[1];
          if (!seen.has(id)) {
            seen.add(id);
            const title = globalMatch[2].replace(/&amp;/g, "&");
            const author = new User("V2EX", "V2EX User", "person.circle", null);
            threads.push(new Thread(id, title, "", author, community, "", 0, 0, false));
          }
        }
        console.info(`[V2EX] Global pattern found ${threads.length} threads`);
        return threads;
      }

      // Primary parsing - more flexible patterns
      const itemRegex = /href="\/t\/(\d+)[^"]*"[^>]*>([^<]+)<\/a>/;
      const authorRegex = /href="\/member\/([^"]+)"/;
      const replyRegex = /class="count[^"]*">(\d+)<\/a>/;

      for (let i = 1; i < cells.length; i++) {
        const cell = cells[i];
        
        const itemMatch = cell.match(itemRegex);
        if (!itemMatch) {
          console.info(`[V2EX] Cell ${i} did not match item pattern`);
          continue;
        }

        const id = itemMatch[1];
        const title = itemMatch[2].replace(/&amp;/g, "&").replace(/&lt;/g, "<").replace(/&gt;/g, ">");

        let authorName = "Unknown";
        const authorMatch = cell.match(authorRegex);
        if (authorMatch) {
          authorName = authorMatch[1];
        }

        let replyCount = 0;
        const replyMatch = cell.match(replyRegex);
        if (replyMatch) {
          replyCount = parseInt(replyMatch[1]);
        }

        const author = new User(authorName, authorName, "person.circle", null);
        threads.push(new Thread(
          id,
          title,
          "",
          author,
          community,
          "",
          0,
          replyCount,
          false
        ));
      }

      console.info(`[V2EX] Parsed ${threads.length} threads`);
      return threads;
    } catch (err) {
      console.error('[V2EX] Fetch threads failed', String(err));
      return [];
    }
  }

  async fetchThreadDetail(threadId: string, page: number): Promise<ThreadDetailResult> {
    const url = `${this.baseURL}/t/${threadId}?p=${page}`;
    console.info(`[V2EX] Fetching detail: ${url}`);

    try {
      const html = await this.fetchHtml(url);

      // Title
      let title = "Unknown";
      const titleMatch = html.match(/<h1>([^<]+)<\/h1>/);
      if (titleMatch) title = titleMatch[1];

      // Content
      let content = "";
      const contentMatch = html.match(/class="topic_content">([\s\S]*?)<\/div>/);
      if (contentMatch) content = this.cleanContent(contentMatch[1]);

      // Author
      let authorName = "Unknown";
      const headerMatch = html.match(/class="header">[\s\S]*?href="\/member\/([^"]+)"/);
      if (headerMatch) authorName = headerMatch[1];

      // Total Pages
      let totalPages = 1;
      const pageMatch = html.match(/class="page_input" [^>]*max="(\d+)"/);
      if (pageMatch) totalPages = parseInt(pageMatch[1]);

      const op = new User(authorName, authorName, "person.circle", null);
      const thread = new Thread(
        threadId,
        title,
        content,
        op,
        new Community(this.id, "V2EX"),
        "",
        0,
        0,
        false
      );

      // Comments
      const comments: Comment[] = [];
      const replyCells = html.split('id="r_');
      for (let i = 1; i < replyCells.length; i++) {
        const cell = replyCells[i];
        
        const cAuthorRegex = /class="dark">([^<]+)<\/a>/;
        const cContentRegex = /class="reply_content">([\s\S]*?)<\/div>/;
        const cTimeRegex = /class="ago"[^>]*>([^<]+)<\/span>/;

        const cId = cell.split('"')[0];
        const aMatch = cell.match(cAuthorRegex);
        const ctMatch = cell.match(cContentRegex);
        const tMatch = cell.match(cTimeRegex);

        if (aMatch && ctMatch) {
          const user = new User(aMatch[1], aMatch[1], "person.circle", null);
          comments.push(new Comment(
            cId,
            user,
            this.cleanContent(ctMatch[1]),
            tMatch ? tMatch[1] : "",
            0,
            null
          ));
        }
      }

      return new ThreadDetailResult(thread, comments, totalPages);
    } catch (err) {
      console.error('[V2EX] Fetch detail failed', String(err));
      throw new Error(String(err));
    }
  }

  async postComment(threadId: string, content: string): Promise<boolean> {
    return false;
  }

  private async fetchHtml(url: string): Promise<string> {
    const httpRequest = http.createHttp();
    const cookies = await DatabaseManager.getInstance().getCookies(this.id);
    
    try {
      const response = await httpRequest.request(url, {
        method: http.RequestMethod.GET,
        header: {
          'User-Agent': "Mozilla/5.0 (iPhone; CPU iPhone OS 17_2 like Mac OS X) AppleWebKit/605.1.15 (KHTML, like Gecko) Version/17.2 Mobile/15E148 Safari/604.1",
          'Accept': 'text/html,application/xhtml+xml,application/xml;q=0.9,*/*;q=0.8',
          'Accept-Language': 'zh-CN,zh;q=0.9,en-US;q=0.8',
          'Referer': 'https://v2ex.com/',
          'Host': 'v2ex.com',
          'Cookie': cookies
        },
        expectDataType: http.HttpDataType.STRING,
        readTimeout: 30000,
        connectTimeout: 30000
      });
      
      if (response.responseCode !== 200) {
        throw new Error(`HTTP Error: ${response.responseCode}`);
      }
      return response.result as string;
    } finally {
      httpRequest.destroy();
    }
  }

  private cleanContent(html: string): string {
    let processed = html;
    
    // Extract images - Parity with full viewer support
    processed = processed.replace(/<img[^>]+src="([^">]+)"[^>]*>/gi, (match: string, src: string): string => {
        if (src.indexOf("/static/img/") !== -1) return ""; // Filter system icons
        const fullSrc = src.startsWith("http") ? src : `${this.baseURL}${src}`;
        return `\n[IMAGE:${fullSrc}]\n`;
    });

    processed = processed.replace(/<br\s*\/?>/gi, "\n")
                         .replace(/<p>/gi, "\n\n")
                         .replace(/<\/p>/gi, "")
                         .replace(/<[^>]+>/g, "");

    processed = processed.replace(/&nbsp;/g, " ")
                         .replace(/&amp;/g, "&")
                         .replace(/&lt;/g, "<")
                         .replace(/&gt;/g, ">")
                         .replace(/&quot;/g, "\"");

    return processed.trim();
  }
}

