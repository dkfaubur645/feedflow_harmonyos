import http from '@ohos.net.http';
import { IForumService, Community, ForumSiteId, Thread, User, Comment, ThreadDetailResult } from '../model/Models';

interface RSSFeedInfo {
  id: string;
  name: string;
  url: string;
  description: string;
}

export class RSSService implements IForumService {
  id: string = ForumSiteId.RSS;
  name: string = 'RSS Feeds';
  logo: string | Resource = $r('app.media.ic_logo_rss');

  private threadCache: Map<string, Thread> = new Map();

  private feeds: RSSFeedInfo[] = [
    { id: "hacker_podcast", name: "Hacker Podcast", url: "https://hacker-podcast.agi.li/rss.xml", description: "Hacker News Recap" },
    { id: "ruanyifeng", name: "Ruanyifeng Blog", url: "https://www.ruanyifeng.com/blog/atom.xml", description: "Tech and Humanities" },
    { id: "oreilly", name: "O'Reilly Radar", url: "https://www.oreilly.com/radar/feed/", description: "Tech Trends" }
  ];

  async fetchCategories(): Promise<Community[]> {
    return this.feeds.map(f => new Community(f.id, f.name, f.description, "RSS", 0, 0));
  }

  async fetchCategoryThreads(community: Community, page: number): Promise<Thread[]> {
    if (page > 1) return [];

    const feed = this.feeds.find(f => f.id === community.id);
    if (!feed) return [];

    console.info(`[RSS] Fetching: ${feed.url}`);

    try {
      const html = await this.fetchHtml(feed.url);
      const threads = this.parseRSS(html, community);
      
      threads.forEach(t => {
        this.threadCache.set(t.id, t);
      });
      
      return threads;
    } catch (err) {
      console.error('[RSS] Fetch failed', String(err));
      return [];
    }
  }

  async fetchThreadDetail(threadId: string, page: number): Promise<ThreadDetailResult> {
    const thread = this.threadCache.get(threadId);
    if (thread) {
       return new ThreadDetailResult(thread, [], 1);
    }
    
    // Fallback Dummy
    const dummy = new Thread(threadId, "Content Unavailable", "Please refresh the feed.", new User("system", "System"), new Community("rss", "RSS"), "", 0, 0, false);
    return new ThreadDetailResult(dummy, [], 1);
  }

  async postComment(threadId: string, content: string): Promise<boolean> {
    return false;
  }

  private async fetchHtml(url: string): Promise<string> {
    const httpRequest = http.createHttp();
    try {
      const response = await httpRequest.request(url, {
        method: http.RequestMethod.GET,
        header: {
          'User-Agent': 'Mozilla/5.0 (iPhone; CPU iPhone OS 17_2 like Mac OS X) AppleWebKit/605.1.15 (KHTML, like Gecko) Version/17.2 Mobile/15E148 Safari/604.1',
          'Accept': 'text/xml, application/xml, text/html, */*'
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

  private parseRSS(xml: string, community: Community): Thread[] {
    const threads: Thread[] = [];
    
    // Determine RSS vs Atom
    const isAtom = xml.indexOf("<entry") !== -1;
    const itemTag = isAtom ? "entry" : "item";
    
    const items = xml.split(`<${itemTag}`);
    for (let i = 1; i < items.length; i++) {
        const item = items[i];
        
        let title = this.extractTag(item, "title");
        let link = isAtom ? this.extractAttribute(item, "link", "href") : this.extractTag(item, "link");
        
        // Strategy for Full Content retrieval:
        // Priority: content:encoded (RSS) -> content (Atom) -> description (RSS) -> summary (Atom)
        let fullContent = this.extractTag(item, "content:encoded") || 
                          this.extractTag(item, "content") || 
                          this.extractTag(item, "description") || 
                          this.extractTag(item, "summary");
                          
        let pubDate = isAtom ? (this.extractTag(item, "updated") || this.extractTag(item, "published")) : this.extractTag(item, "pubDate");
        let author = isAtom ? this.extractTag(item, "name") : (this.extractTag(item, "dc:creator") || this.extractTag(item, "author"));
        
        if (author === "") author = "Author";
        
        // Use link as ID
        if (link === "") link = Date.now().toString() + i;

        const user = new User(author, author, "person.circle", "RSS");
        threads.push(new Thread(
            link,
            this.cleanHtml(title),
            this.cleanContent(fullContent),
            user,
            community,
            this.formatDate(pubDate),
            0,
            0,
            false
        ));
    }
    
    return threads;
  }

  private extractTag(html: string, tag: string): string {
    // Handling namespaced tags like content:encoded
    const safeTag = tag.replace(":", "\\:");
    const regex = new RegExp(`<${safeTag}[^>]*>([\\s\\S]*?)<\\/${safeTag}>`, 'i');
    const match = html.match(regex);
    if (match) {
        let content = match[1];
        if (content.indexOf("<![CDATA[") !== -1) {
            content = content.replace("<![CDATA[", "").replace("]]>", "");
        }
        return content.trim();
    }
    return "";
  }

  private extractAttribute(html: string, tag: string, attr: string): string {
    const regex = new RegExp(`<${tag}[^>]*${attr}=["']([^"']+)["'][^>]*>`, 'i');
    const match = html.match(regex);
    return match ? match[1] : "";
  }

  private cleanHtml(html: string): string {
    return html.replace(/<[^>]+>/g, "")
               .replace(/&amp;/g, "&")
               .replace(/&lt;/g, "<")
               .replace(/&gt;/g, ">")
               .replace(/&quot;/g, "\"")
               .replace(/&#39;/g, "'");
  }

  private cleanContent(html: string): string {
    if (!html) return "";
    let processed = html;
    
    // Remove scripts and styles
    processed = processed.replace(/<script[^>]*>[\s\S]*?<\/script>/gi, "");
    processed = processed.replace(/<style[^>]*>[\s\S]*?<\/style>/gi, "");

    // Extract images
    processed = processed.replace(/<img[^>]+src=["']([^"']+)["'][^>]*>/gi, (match: string, src: string): string => {
        return `\n[IMAGE:${src}]\n`;
    });

    processed = processed.replace(/<br\s*\/?>/gi, "\n")
                         .replace(/<\/p>/gi, "\n\n")
                         .replace(/<p>/gi, "")
                         .replace(/<[^>]+>/g, "");

    processed = processed.replace(/&nbsp;/g, " ")
                         .replace(/&amp;/g, "&")
                         .replace(/&lt;/g, "<")
                         .replace(/&gt;/g, ">")
                         .replace(/&quot;/g, "\"")
                         .replace(/&#39;/g, "'")
                         .replace(/&hellip;/g, "...");

    // Consolidate consecutive empty lines (Ruanyifeng logic)
    // Replaces 3 or more newlines with just 2 (one blank line between paragraphs)
    processed = processed.replace(/\n\s*\n\s*\n+/g, "\n\n");
    // Also clean up leading/trailing spaces on individual lines to ensure proper consolidation
    processed = processed.split('\n').map(line => line.trimEnd()).join('\n');

    return processed.trim();
  }

  private formatDate(dateStr: string): string {
    if (!dateStr) return "";
    try {
        const date = new Date(dateStr);
        if (isNaN(date.getTime())) return "Recently";
        
        const now = new Date();
        const diff = (now.getTime() - date.getTime()) / 1000;
        if (diff < 60) return "now";
        if (diff < 3600) return `${Math.floor(diff / 60)}m`;
        if (diff < 86400) return `${Math.floor(diff / 3600)}h`;
        return `${Math.floor(diff / 86400)}d`;
    } catch (e) {
        return "Recently";
    }
  }
}
