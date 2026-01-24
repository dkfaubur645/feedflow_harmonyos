import http from '@ohos.net.http';
import util from '@ohos.util';
import { IForumService, Community, ForumSiteId, Thread, User, Comment, ThreadDetailResult, ParsedContent } from '../model/Models';
import { DatabaseManager } from '../database/DatabaseManager';
import { CacheManager } from '../utils/CacheManager';
import { GBKHelper } from '../utils/GBKHelper';

export class FourD4YService implements IForumService {
  id: string = ForumSiteId.FourD4Y;
  name: string = '4D4Y';
  logo: string | Resource = $r('app.media.ic_logo_4d4y');

  private baseURL = "https://www.4d4y.com/forum";
  private currentFormHash: string | null = null;
  private currentFid: string | null = null;

  async fetchCategories(): Promise<Community[]> {
    return this.fetchCategoriesInternal(0);
  }

  private async fetchCategoriesInternal(retryCount: number): Promise<Community[]> {
    const url = `${this.baseURL}/index.php`;
    console.info(`[4D4Y] Fetching Categories URL: ${url}`);

    try {
      const html = await this.fetchContent(url);
      
      // Basic extraction of formhash if available to help with posting
      const fhRegex = /formhash=([a-zA-Z0-9]+)/;
      const fhMatch = html.match(fhRegex);
      if (fhMatch) this.currentFormHash = fhMatch[1];

      const communities: Community[] = [];
      const regex = /href="forumdisplay\.php\?fid=(\d+)[^"]*"[^>]*>([^<]+)<\/a>/gi;
      let match: RegExpExecArray | null;

      while ((match = regex.exec(html)) !== null) {
        const fid = match[1];
        const name = match[2];
        if (!communities.find(c => c.id === fid)) {
          communities.push(new Community(fid, name, "", "Forum", 0, 0));
        }
      }
      return communities;
    } catch (err) {
      console.error('[4D4Y] Fetch Categories Failed', JSON.stringify(err));
      return [];
    }
  }

  async fetchCategoryThreads(community: Community, page: number): Promise<Thread[]> {
    this.currentFid = community.id;
    const pageParam = page > 1 ? `&page=${page}` : '';
    const url = `${this.baseURL}/forumdisplay.php?fid=${community.id}${pageParam}`;

    try {
      const html = await this.fetchContent(url);
      const threads: Thread[] = [];
      const rowRegex = /<tbody[^>]*id="(?:normalthread_|thread_)(\d+)"[^>]*>([\s\S]*?)<\/tbody>/gi;
      let match: RegExpExecArray | null;

      while ((match = rowRegex.exec(html)) !== null) {
        const tid = match[1];
        const rowContent = match[2];

        const titleRegex = /href="viewthread\.php\?tid=\d+[^\"]*"[^>]*>([^<]+)<\/a>/i;
        const titleMatch = rowContent.match(titleRegex);
        const title = titleMatch ? this.decodeHtmlEntities(titleMatch[1]) : "Unknown Title";

        const authorRegex = /<td\s+class="author"[^>]*>[\s\S]*?<a[^>]*>([^<]+)<\/a>/i;
        const authorMatch = rowContent.match(authorRegex);
        const authorName = authorMatch ? authorMatch[1].trim() : "Unknown";

        const numsRegex = /<td\s+class="nums"[^>]*>[\s\S]*?<strong>(\d+)<\/strong>/i;
        const numsMatch = rowContent.match(numsRegex);
        const replyCount = numsMatch ? parseInt(numsMatch[1]) : 0;

        const author = new User("0", authorName, "", "Member");

        if (!threads.find(t => t.id === tid)) {
             threads.push(new Thread(tid, title, "", author, community, "", 0, replyCount, false));
        }
      }
      return threads;
    } catch (e) {
      console.error('[4D4Y] Fetch Threads Failed', String(e));
      return [];
    }
  }

  async fetchThreadDetail(threadId: string, page: number): Promise<ThreadDetailResult> {
    const url = `${this.baseURL}/viewthread.php?tid=${threadId}&page=${page}`;
    
    try {
      const html = await this.fetchContent(url);
      
      const fidRegex = /forumdisplay\.php\?fid=(\d+)/;
      const fidMatch = html.match(fidRegex);
      if (fidMatch) this.currentFid = fidMatch[1];
      
      const formHashRegex = /formhash=([a-zA-Z0-9]+)/;
      const fhMatch = html.match(formHashRegex);
      if (fhMatch) this.currentFormHash = fhMatch[1];

      const titleRegex = /<title>(.*?)(?: - |<)/i;
      const titleMatch = html.match(titleRegex);
      const title = titleMatch ? this.decodeHtmlEntities(titleMatch[1]) : "Unknown Topic";
      
      const contentRegex = /id="postmessage_(\d+)"[^>]*>([\s\S]*?)<\/td>/gi;
      const authorRegex = /class="postauthor"[^>]*>[\s\S]*?class="postinfo"[^>]*>[\s\S]*?<a[^>]*>([^<]+)<\/a>/gi;
      
      const authors: string[] = [];
      let am: RegExpExecArray | null;
      while ((am = authorRegex.exec(html)) !== null) {
          authors.push(am[1].trim());
      }
      
      const contents: ParsedContent[] = [];
      let cm: RegExpExecArray | null;
      while ((cm = contentRegex.exec(html)) !== null) {
          contents.push(new ParsedContent(cm[1], cm[2]));
      }
      
      let mainThread: Thread | null = null;
      const comments: Comment[] = [];
      const count = Math.min(authors.length, contents.length);
      for (let i = 0; i < count; i++) {
          const authorName = authors[i];
          const contentObj = contents[i];
          const user = new User("0", authorName, "", "Member");
          
          if (page === 1 && i === 0) {
              mainThread = new Thread(threadId, title, this.cleanContent(contentObj.text), user, new Community(this.currentFid || "0", "", "", "", 0, 0), "Just now", 0, count - 1, false);
          } else {
              comments.push(new Comment(contentObj.pid, user, this.cleanContent(contentObj.text), "", 0, null));
          }
      }
      
      if (!mainThread) {
          mainThread = new Thread(threadId, title, "Error parsing content", new User("0", "System", "", ""), new Community("0", "", "", "", 0, 0), "", 0, 0, false);
      }

      // 0. Extract Max Pages
      let totalPages = 1;
      const pagesRegex = /<div class="pages">([\s\S]*?)<\/div>/i;
      const pagesMatch = html.match(pagesRegex);
      if (pagesMatch) {
          const pagesContent = pagesMatch[1];
          const numRegex = /(?:>|\s)(\d+)(?:<|\s)/g;
          let nm: RegExpExecArray | null;
          let nums: number[] = [];
          while ((nm = numRegex.exec(pagesContent)) !== null) {
              nums.push(parseInt(nm[1]));
          }
          if (nums.length > 0) {
              totalPages = Math.max(...nums);
          }
      }
      
      return new ThreadDetailResult(mainThread, comments, totalPages);
    } catch (e) {
      console.error('[4D4Y] Fetch Detail Failed', String(e));
      return new ThreadDetailResult(
          new Thread(threadId, "Error", "", new User("0", "", "", ""), new Community("0", "", "", "", 0, 0), "", 0, 0, false),
          [],
          1
      );
    }
  }

  async postComment(threadId: string, content: string, parentId?: string): Promise<boolean> {
      if (!this.currentFormHash) return false;

      const fid = this.currentFid || "0";
      const sidParam = ""; // Add SID if needed, but cookies usually suffice
      const url = `${this.baseURL}/post.php?action=reply&fid=${fid}&tid=${threadId}&extra=&replysubmit=yes&inajax=1${sidParam}`;
      
      // Build form data with GBK encoding for message
      const postDataMap: Record<string, string> = {
          "formhash": this.currentFormHash,
          "posttime": Math.floor(Date.now() / 1000).toString(),
          "wysiwyg": "1",
          "noticeauthor": "",
          "noticetrimstr": "",
          "noticeauthormsg": "",
          "subject": "",
          "message": content,
          "replysubmit": "yes",
          "inajax": "1"
      };

      if (parentId) {
          postDataMap["reppost"] = parentId;
      }

      // Manual construction of the body string to allow manual GBK encoding of values
      let bodyParts: string[] = [];
      const keys = Object.keys(postDataMap);
      for (let key of keys) {
          let value = postDataMap[key];
          let encodedValue = (key === "message" || key === "subject") ? this.gbkEncode(value) : encodeURIComponent(value);
          bodyParts.push(`${key}=${encodedValue}`);
      }
      const bodyString = bodyParts.join("&");

      const httpRequest = http.createHttp();
      try {
          const cookies = await DatabaseManager.getInstance().getCookies(this.id);
          const response = await httpRequest.request(url, {
              method: http.RequestMethod.POST,
              extraData: bodyString,
              header: {
                 'Content-Type': 'application/x-www-form-urlencoded',
                 'User-Agent': "Mozilla/5.0 (Macintosh; Intel Mac OS X 10_15_7) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/120.0.0.0 Safari/537.36",
                 'Cookie': cookies,
                 'Referer': `${this.baseURL}/viewthread.php?tid=${threadId}`,
                 'Origin': "https://www.4d4y.com"
              },
              expectDataType: http.HttpDataType.ARRAY_BUFFER
          });
          
          let responseBody = "";
          if (response.result instanceof ArrayBuffer) {
              const textDecoder = util.TextDecoder.create("gbk");
              responseBody = textDecoder.decodeToString(new Uint8Array(response.result));
          }

          if (responseBody.includes("succeed") || responseBody.includes("成功")) {
              console.info('[4D4Y] Reply successful.');
              return true;
          } else {
              console.warn('[4D4Y] Reply might have failed. Response:', responseBody);
              return response.responseCode === 200;
          }
      } catch (e) {
          console.error('[4D4Y] Post comment error:', String(e));
          return false;
      } finally {
          httpRequest.destroy();
      }
  }

  /**
   * Encodes a string into GBK percent-encoding using GBKHelper.
   */
  private gbkEncode(str: string): string {
      return GBKHelper.encode(str);
  }


  async login(username: string, password: string): Promise<boolean> {
    console.info(`[4D4Y] Logging in as ${username}...`);
    const url = `${this.baseURL}/logging.php?action=login&loginsubmit=yes&inajax=1`;
    const postBody = `username=${encodeURIComponent(username)}&password=${encodeURIComponent(password)}&cookietime=2592000`;

    const httpRequest = http.createHttp();
    try {
      const response = await httpRequest.request(url, {
        method: http.RequestMethod.POST,
        extraData: postBody,
        header: {
          'Content-Type': 'application/x-www-form-urlencoded',
          'User-Agent': "Mozilla/5.0 (Macintosh; Intel Mac OS X 10_15_7) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/120.0.0.0 Safari/537.36"
        },
        expectDataType: http.HttpDataType.STRING
      });

      let setCookie = response.header['set-cookie'] as string | string[];
      if (setCookie) {
          const newCookies = Array.isArray(setCookie) ? setCookie.join('; ') : setCookie.toString();
          console.info('[4D4Y] Login successful, retrieved cookies.');
          await DatabaseManager.getInstance().saveCookies(this.id, newCookies);
          return true;
      }
      return false;
    } catch(e) {
      console.error('[4D4Y] Login Request Failed', String(e));
      return false;
    } finally {
      httpRequest.destroy();
    }
  }

  private async fetchContent(url: string): Promise<string> {
    const httpRequest = http.createHttp();
    const cookies = await DatabaseManager.getInstance().getCookies(this.id);

    try {
      const response = await httpRequest.request(url, {
        method: http.RequestMethod.GET,
        header: {
          'User-Agent': "Mozilla/5.0 (Macintosh; Intel Mac OS X 10_15_7) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/120.0.0.0 Safari/537.36",
          'Cookie': cookies
        },
        expectDataType: http.HttpDataType.ARRAY_BUFFER
      });

      if (response.responseCode === 200 && response.result instanceof ArrayBuffer) {
          const textDecoder = util.TextDecoder.create("gbk");
          return textDecoder.decodeToString(new Uint8Array(response.result));
      }
      return "";
    } catch (e) {
      console.error('[4D4Y] HTTP Error', String(e));
      throw new Error(String(e));
    } finally {
      httpRequest.destroy();
    }
  }

  private cleanContent(html: string): string {
    let processed = html;
    processed = processed.replace(/<div\s+class="t_attach"[^>]*>[\s\S]*?<\/div>/gi, "");
    processed = processed.replace(/<ignore_js_op>[\s\S]*?<\/ignore_js_op>/gi, "");
    processed = processed.replace(/<img\s+([^>]+)>/gi, (match: string, attrs: string): string => {
        const srcMatch = attrs.match(/src="([^">]+)"/i);
        const zoomMatch = attrs.match(/onclick="zoom\(this,\s*'([^']+)'\)"/i);
        const src = srcMatch ? srcMatch[1] : "";
        const original = zoomMatch ? zoomMatch[1] : (src || "");

        if (!src) return "";
        if (src.includes("smilies") || src.includes("images/default") || src.includes("images/common")) {
            return "";
        }
        
        const fullSrc = src.startsWith("http") ? src : `${this.baseURL}/${src}`;
        const fullOriginal = original.startsWith("http") ? original : `${this.baseURL}/${original}`;
        
        return `\n[IMAGE:${fullSrc}|${fullOriginal}]\n`;
    });
    processed = processed.replace(/<br \/>/gi, "\n").replace(/<br>/gi, "\n").replace(/<\/p>/gi, "\n\n");
    processed = processed.replace(/<[^>]+>/g, "");
    processed = this.decodeHtmlEntities(processed);
    
    // Aggressive whitespace consolidation
    processed = processed.replace(/(\s*[\r\n]\s*){3,}/g, "\n\n");
    processed = processed.replace(/[\u200B-\u200D\uFEFF]/g, ""); 
    
    return processed.trim();
  }

  private decodeHtmlEntities(text: string): string {
    if (!text) return "";
    return text.replace(/&(#(?:\d+|x[a-fA-F\d]+)|[a-zA-Z]+);/g, (match: string, entity: string): string => {
      if (entity.startsWith("#")) {
        try {
          let code: number;
          if (entity[1] === 'x' || entity[1] === 'X') {
            code = parseInt(entity.substring(2), 16);
          } else {
            code = parseInt(entity.substring(1), 10);
          }
          return String.fromCodePoint(code);
        } catch (e) {
          return match;
        }
      }
      const namedEntities: Record<string, string> = {
        'nbsp': ' ', 'amp': '&', 'lt': '<', 'gt': '>', 'quot': '"', 'apos': "'",
        'mdash': '—', 'ldquo': '“', 'rdquo': '”', 'lsquo': '‘', 'rsquo': '’',
        'hellip': '…', 'middot': '·'
      };
      return namedEntities[entity] || match;
    });
  }
}
