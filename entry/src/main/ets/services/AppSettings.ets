import { DatabaseManager } from '../database/DatabaseManager';

// AppSettings - Manages app-wide settings including theme and language
export class AppSettings {
  private static instance: AppSettings;
  
  // Settings keys
  private static readonly KEY_DARK_MODE = 'isDarkMode';
  private static readonly KEY_LANGUAGE = 'app_language';
  
  // Cached values
  private _isDarkMode: boolean = true;
  private _currentLanguage: string = 'en';
  private initialized: boolean = false;
  
  private constructor() {}
  
  public static getInstance(): AppSettings {
    if (!AppSettings.instance) {
      AppSettings.instance = new AppSettings();
    }
    return AppSettings.instance;
  }
  
  public async init(): Promise<void> {
    if (this.initialized) return;
    
    const db = DatabaseManager.getInstance();
    
    // Load dark mode preference
    const darkModeStr = await db.getSetting(AppSettings.KEY_DARK_MODE);
    this._isDarkMode = darkModeStr === null ? true : darkModeStr === 'true';
    
    // Load language preference
    const langStr = await db.getSetting(AppSettings.KEY_LANGUAGE);
    this._currentLanguage = langStr || 'en';
    
    this.initialized = true;
    console.info(`[AppSettings] Initialized: darkMode=${this._isDarkMode}, language=${this._currentLanguage}`);
  }
  
  // Dark Mode
  public get isDarkMode(): boolean {
    return this._isDarkMode;
  }
  
  public async setDarkMode(value: boolean): Promise<void> {
    this._isDarkMode = value;
    await DatabaseManager.getInstance().saveSetting(AppSettings.KEY_DARK_MODE, value.toString());
    console.info(`[AppSettings] Dark mode set to: ${value}`);
  }
  
  // Language
  public get currentLanguage(): string {
    return this._currentLanguage;
  }
  
  public async setLanguage(lang: string): Promise<void> {
    this._currentLanguage = lang;
    await DatabaseManager.getInstance().saveSetting(AppSettings.KEY_LANGUAGE, lang);
    console.info(`[AppSettings] Language set to: ${lang}`);
  }
  
  // Localization - returns translated string for key
  public localizedString(key: string): string {
    const translations: Record<string, Record<string, string>> = {
      // Navigation & Common
      'select_community': { 'en': 'Select a Community', 'zh': '选择社区' },
      'cancel': { 'en': 'Cancel', 'zh': '取消' },
      'done': { 'en': 'Done', 'zh': '完成' },
      'save': { 'en': 'Save', 'zh': '保存' },
      'close': { 'en': 'Close', 'zh': '关闭' },
      'loading': { 'en': 'Loading...', 'zh': '加载中...' },
      'no_data': { 'en': 'No data', 'zh': '暂无数据' },
      'refresh': { 'en': 'Refresh', 'zh': '刷新' },
      
      // Login View
      'login': { 'en': 'Login', 'zh': '登录' },
      'login_success': { 'en': 'Login successful', 'zh': '登录成功' },
      'login_failed': { 'en': 'Login failed, please check username and password', 'zh': '登录失败，请检查用户名和密码' },
      'login_error': { 'en': 'Error occurred during login', 'zh': '登录时发生错误' },
      'select_site': { 'en': 'Select Site', 'zh': '选择站点' },
      'site': { 'en': 'Site', 'zh': '站点' },
      'credentials': { 'en': 'Credentials', 'zh': '凭证' },
      'username': { 'en': 'Username', 'zh': '用户名' },
      'password': { 'en': 'Password', 'zh': '密码' },
      'save_credentials': { 'en': 'Save Credentials', 'zh': '保存凭证' },
      'credentials_saved': { 'en': 'Credentials saved successfully!', 'zh': '凭证保存成功！' },
      'note': { 'en': 'Note', 'zh': '注意' },
      'credentials_note': { 
        'en': 'Credentials are stored locally on your device.', 
        'zh': '凭证存储在您的设备上。' 
      },
      'browser_verify': { 'en': 'Browser Verification', 'zh': '浏览器验证' },
      
      // Web Verification View
      'steps': { 'en': 'Steps:', 'zh': '步骤：' },
      'verify_step_1': { 'en': '1. Wait for page to load (Cloudflare verification will complete automatically)', 'zh': '1. 等待页面加载完成（Cloudflare 验证会自动完成）' },
      'verify_step_2': { 'en': '2. If login required, please log in your account in the browser', 'zh': '2. 如果需要登录，请在浏览器中登录您的账号' },
      'verify_step_3': { 'en': '3. Click the "Done" button in the top-left to save the session', 'zh': '3. 点击左上角「完成」按钮保存会话' },
      'verify_success': { 'en': 'Verification successful!', 'zh': '验证成功！' },
      'verify_failed': { 'en': 'No verification content detected, please ensure the page is fully loaded before retrying', 'zh': '未检测到验证内容，请确保页面加载完成后重试' },
      'save_failed': { 'en': 'Save failed, please retry', 'zh': '保存失败，请重试' },

      // Bookmarks
      'bookmarks': { 'en': 'Bookmarks', 'zh': '书签' },
      'no_bookmarks': { 'en': 'No bookmarks yet', 'zh': '暂无书签' },
      'bookmark_added': { 'en': 'Bookmark added', 'zh': '已添加书签' },
      'bookmark_removed': { 'en': 'Bookmark removed', 'zh': '已移除书签' },
      
      // Settings
      'settings': { 'en': 'Settings', 'zh': '设置' },
      'gemini_api_key': { 'en': 'Gemini API Key', 'zh': 'Gemini API 密钥' },
      'enter_api_key': { 'en': 'Enter API Key', 'zh': '输入 API 密钥' },
      'api_key_note': { 'en': 'Get your API key from Google AI Studio', 'zh': '从 Google AI Studio 获取您的 API 密钥' },
      
      // AI Summary
      'ai_assistant': { 'en': 'AI Assistant', 'zh': 'AI 助手' },
      'gemini_analyzing': { 'en': 'Gemini is analyzing the content...', 'zh': 'Gemini 正在分析内容...' },
      'failed_summary': { 'en': 'Failed to generate summary.', 'zh': '生成摘要失败。' },
      'check_api_key': { 'en': 'Please check your API Key in Settings.', 'zh': '请在设置中检查您的 API 密钥。' },
      'try_again': { 'en': 'Try Again', 'zh': '重试' },
      'gemini_summary': { 'en': 'Gemini Summary', 'zh': 'Gemini 摘要' },
      
      // Thread Detail
      'reply': { 'en': 'Reply', 'zh': '回复' },
      'reply_placeholder': { 'en': 'Reply to thread...', 'zh': '回复主题...' },
      'reply_success': { 'en': 'Reply Success!', 'zh': '回复成功！' },
      'reply_failed': { 'en': 'Reply Failed. Check login status.', 'zh': '回复失败。请检查登录状态。' },
      'comments': { 'en': 'Comments', 'zh': '评论' },
      'load_more': { 'en': 'Load More', 'zh': '加载更多' },
      
      // Thread List
      'threads': { 'en': 'Threads', 'zh': '主题' },
      'replies': { 'en': 'replies', 'zh': '回复' },
      
      // Communities
      'communities': { 'en': 'Communities', 'zh': '社区' },
      'topics': { 'en': 'topics', 'zh': '话题' },

      // Error Messages
      'cloudflare_blocked': { 'en': 'Cloudflare detected. Please verify via browser.', 'zh': 'Cloudflare 检测到。请通过浏览器验证。' },
      'threads_load_failed': { 'en': 'Failed to load threads', 'zh': '加载主题列表失败' },
      'threads_empty_retry': { 'en': 'No threads received, keeping cached data', 'zh': '未获取到主题，保留缓存数据' },
      'thread_load_failed': { 'en': 'Failed to load thread details', 'zh': '加载主题详情失败' },
      'comments_load_failed': { 'en': 'Failed to load more comments', 'zh': '加载更多评论失败' },
    };
    
    const langDict = translations[key];
    if (langDict) {
      return langDict[this._currentLanguage] || langDict['en'] || key;
    }
    return key;
  }
}

// Convenience function for localization
export function L(key: string): string {
  return AppSettings.getInstance().localizedString(key);
}
