import http from '@ohos.net.http';
import util from '@ohos.util';
import { IForumService, Community, ForumSiteId, Thread, User, Comment, ThreadDetailResult, ParsedContent } from '../model/Models';
import { DatabaseManager } from '../database/DatabaseManager';
import { CacheManager } from '../utils/CacheManager';
import { GBKHelper } from '../utils/GBKHelper';
import { NetworkConstants } from '../utils/NetworkConstants';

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
      // Parse thread list from mobile HTML structure
      const threadRowsRegex = /<tr>([\s\S]*?viewthread\.php\?tid=\d+[\s\S]*?)<\/tr>/gi;
      let rowMatch: RegExpExecArray | null;
      
      while ((rowMatch = threadRowsRegex.exec(html)) !== null) {
        const rowContent = rowMatch[1];
        
        // Extract thread ID
        const tidMatch = rowContent.match(/viewthread\.php\?tid=(\d+)/i);
        if (!tidMatch) continue;
        const tid = tidMatch[1];
        
        // Extract title
        const titleMatch = rowContent.match(/<a[^>]*class="title"[^>]*>([^<]+)<\/a>/i);
        const title = titleMatch ? this.decodeHtmlEntities(titleMatch[1]) : "Unknown Title";
        
        // Extract author (first user link in the row)
        const authorMatch = rowContent.match(/<a href="space\.php\?uid=\d+"[^>]*>([^<]+)<\/a>/i);
        const authorName = authorMatch ? authorMatch[1].trim() : "Unknown";
        
        // Extract date (appears after author slash)
        const dateMatch = rowContent.match(/\/\s*([^<]+)<\/p>/i);
        const rawDate = dateMatch ? dateMatch[1].trim() : "";
        const createdAt = rawDate ? this.formatDate(rawDate) : "";
        
        // Extract reply count
        const replyMatch = rowContent.match(/<a[^>]*class="num"[^>]*>(\d+)<\/a>/i);
        const replyCount = replyMatch ? parseInt(replyMatch[1]) : 0;
        
        const author = new User("0", authorName, "", "Member");
        
        if (!threads.find(t => t.id === tid)) {
          threads.push(new Thread(tid, title, "", author, community, createdAt, 0, replyCount, false));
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
    console.info(`[4D4Y] Fetching thread detail from: ${url}`);
    
    try {
      const html = await this.fetchContent(url);
      
      const fidRegex = /forumdisplay\.php\?fid=(\d+)/;
      const fidMatch = html.match(fidRegex);
      if (fidMatch) this.currentFid = fidMatch[1];
      
      const formHashRegex = /formhash=([a-zA-Z0-9]+)/;
      const fhMatch = html.match(formHashRegex);
      if (fhMatch) this.currentFormHash = fhMatch[1];

      // Extract title from <title> tag (fallback)
      const titleRegex = /<title>(.*?)(?: - |<)/i;
      const titleMatch = html.match(titleRegex);
      const title = titleMatch ? this.decodeHtmlEntities(titleMatch[1]) : "Unknown Topic";
      console.info(`[4D4Y] Extracted title: ${title}`);
      
      // Main post container (mobile version) - match everything until the detailbtn div
      const mainPostRegex = /<div class="w bordertop detail">([\s\S]*?)<div class="w detailbtn bordertop">/i;
      const mainPostMatch = html.match(mainPostRegex);
      
      let mainThread: Thread | null = null;
      const comments: Comment[] = [];
      
      if (mainPostMatch) {
        const mainContent = mainPostMatch[1];
        console.info(`[4D4Y] Found main post container, length: ${mainContent.length}`);
        
        // Extract author name (first link in sub div)
        const authorRegex = /<div class="sub">[\s\S]*?<a href="space\.php\?uid=\d+"[^>]*>([^<]+)<\/a>/i;
        const authorMatch = mainContent.match(authorRegex);
        const authorName = authorMatch ? authorMatch[1].trim() : "Unknown";
        console.info(`[4D4Y] Main post author: ${authorName}`);
        
        // Extract date
        const dateRegex = /<em id="authorposton\d+">发表于 ([^<]+)<\/em>/i;
        const dateMatch = mainContent.match(dateRegex);
        const rawDate = dateMatch ? dateMatch[1].trim() : "";
        const timeAgo = rawDate ? this.formatDate(rawDate) : "";
        console.info(`[4D4Y] Main post date: ${rawDate}, formatted: ${timeAgo}`);
        
        // Extract main post content (detailcon div)
        const contentRegex = /<div class="detailcon" id="pid\d+">([\s\S]*?)<\/div>/i;
        const contentMatch = mainContent.match(contentRegex);
        const mainPostHtml = contentMatch ? contentMatch[1] : "";
        console.info(`[4D4Y] Main post HTML length: ${mainPostHtml.length}`);
        const cleanedContent = this.cleanContent(mainPostHtml);
        console.info(`[4D4Y] Main post cleaned length: ${cleanedContent.length}`);
        
        const user = new User("0", authorName, "", "Member");
        const community = new Community(this.currentFid || "0", "", "", "", 0, 0);
        
        mainThread = new Thread(threadId, title, cleanedContent, user, community, timeAgo, 0, 0, false);
      } else {
        console.warn(`[4D4Y] No main post container found in HTML`);
      }
      
      // Extract replies from replylist
      const replyListRegex = /<div class="w replylist">[\s\S]*?<ul>([\s\S]*?)<\/ul>/i;
      const replyListMatch = html.match(replyListRegex);
      
      if (replyListMatch) {
        const replyListHtml = replyListMatch[1];
        console.info(`[4D4Y] Found reply list, length: ${replyListHtml.length}`);
        // Each reply is an <li id="pid\d+">...</li>
        const replyRegex = /<li id="pid(\d+)">([\s\S]*?)<\/li>/gi;
        let replyMatch: RegExpExecArray | null;
        
        while ((replyMatch = replyRegex.exec(replyListHtml)) !== null) {
          const pid = replyMatch[1];
          const replyContent = replyMatch[2];
          
          // Extract author from replytop
          const replyAuthorRegex = /<div class="replytop">[\s\S]*?<a href="space\.php\?uid=\d+"[^>]*>([^<]+)<\/a>/i;
          const replyAuthorMatch = replyContent.match(replyAuthorRegex);
          const replyAuthorName = replyAuthorMatch ? replyAuthorMatch[1].trim() : "Unknown";
          
          // Extract date from replytop (format: / 2026-1-22 22:41 )
          const replyDateRegex = /\/\s*([^<]+)\s*<\/div>/i;
          const replyDateMatch = replyContent.match(replyDateRegex);
          let replyRawDate = replyDateMatch ? replyDateMatch[1].trim() : "";
          // Remove leading slash if present
          replyRawDate = replyRawDate.replace(/^\s*\/?\s*/, '');
          const replyTimeAgo = replyRawDate ? this.formatDate(replyRawDate) : "";
          
          // Extract reply text from replycon div
          const replyTextRegex = /<div class="replycon">([\s\S]*?)<\/div>/i;
          const replyTextMatch = replyContent.match(replyTextRegex);
          const replyHtml = replyTextMatch ? replyTextMatch[1] : "";
          const cleanedReply = this.cleanContent(replyHtml);
          
          const replyUser = new User("0", replyAuthorName, "", "Member");
          comments.push(new Comment(pid, replyUser, cleanedReply, replyTimeAgo, 0, null));
        }
        console.info(`[4D4Y] Extracted ${comments.length} comments`);
      } else {
        console.warn(`[4D4Y] No reply list found in HTML`);
      }
      
      if (!mainThread) {
          mainThread = new Thread(threadId, title, "Error parsing content", new User("0", "System", "", ""), new Community("0", "", "", "", 0, 0), "", 0, 0, false);
      }

      // Extract total pages from seclist div
      let totalPages = 1;
      const pagesRegex = /<div class="w seclist">[\s\S]*?<strong class="fade">(\d+)\/(\d+)<\/strong>/i;
      const pagesMatch = html.match(pagesRegex);
      if (pagesMatch && pagesMatch[2]) {
          totalPages = parseInt(pagesMatch[2]);
          console.info(`[4D4Y] Found total pages: ${totalPages}`);
      } else {
          // Fallback: look for page numbers in pagination
          const pageNumRegex = /(?:>|\s)(\d+)(?:<|\s)/g;
          let pageNums: number[] = [];
          let pm: RegExpExecArray | null;
          while ((pm = pageNumRegex.exec(html)) !== null) {
              const num = parseInt(pm[1]);
              if (num > 0 && num < 100) pageNums.push(num);
          }
          if (pageNums.length > 0) {
              totalPages = Math.max(...pageNums);
              console.info(`[4D4Y] Fallback total pages: ${totalPages}`);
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
                 'User-Agent': NetworkConstants.USER_AGENT,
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
          'User-Agent': NetworkConstants.USER_AGENT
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
          'User-Agent': NetworkConstants.USER_AGENT,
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

  private formatDate(rawDate: string): string {
    if (!rawDate) return "";
    
    try {
      // Remove time portion if present
      const dateStr = rawDate.split(' ')[0].trim();
      const parts = dateStr.split('-');
      if (parts.length < 3) return rawDate;
      
      const year = parseInt(parts[0]);
      const month = parseInt(parts[1]);
      const day = parseInt(parts[2]);
      
      // Validate date components
      if (isNaN(year) || isNaN(month) || isNaN(day)) return rawDate;
      if (month < 1 || month > 12 || day < 1 || day > 31) return rawDate;
      
      // Create a date object (local time)
      const date = new Date(year, month - 1, day);
      if (isNaN(date.getTime())) return rawDate;
      
      const now = new Date();
      const diffMs = now.getTime() - date.getTime();
      const diffDays = Math.floor(diffMs / (1000 * 60 * 60 * 24));
      
      if (diffDays < 1) return "today";
      if (diffDays < 7) return `${diffDays}d`;
      if (diffDays < 30) return `${Math.floor(diffDays / 7)}w`;
      if (diffDays < 365) return `${Math.floor(diffDays / 30)}m`;
      return `${Math.floor(diffDays / 365)}y`;
    } catch (e) {
      console.warn('[4D4Y] Date parsing failed for:', rawDate, e);
      return rawDate;
    }
  }
}
