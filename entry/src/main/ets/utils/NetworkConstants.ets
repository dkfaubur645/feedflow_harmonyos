/**
 * NetworkConstants - centralized network configuration constants.
 * Contains User-Agent strings and other network-related constants.
 */
export class NetworkConstants {
  // Mobile Edge browser User-Agent for Android
  public static readonly USER_AGENT: string = "Mozilla/5.0 (Linux; Android 10; Pixel 3) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/120.0.0.0 Mobile Safari/537.36 Edg/120.0.0.0";
  
  // Common HTTP headers
  public static readonly DEFAULT_HEADERS: Record<string, string> = {
    'Accept': 'text/html,application/xhtml+xml,application/xml;q=0.9,*/*;q=0.8',
    'Accept-Language': 'zh-CN,zh;q=0.9,en-US;q=0.8',
    'Accept-Encoding': 'gzip, deflate, br'
  };
  
  // Timeout constants (in milliseconds)
  public static readonly CONNECT_TIMEOUT: number = 30000;
  public static readonly READ_TIMEOUT: number = 30000;
}