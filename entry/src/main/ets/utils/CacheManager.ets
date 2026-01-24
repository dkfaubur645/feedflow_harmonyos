import dataPreferences from '@ohos.data.preferences';

export class CacheManager {
  private static instance: CacheManager;
  private preferences: dataPreferences.Preferences | null = null;
  private readonly PREF_NAME = 'feedflow_cache';

  private constructor() {}

  public static getInstance(): CacheManager {
    if (!CacheManager.instance) {
      CacheManager.instance = new CacheManager();
    }
    return CacheManager.instance;
  }

  public async init(context: Context): Promise<void> {
    if (this.preferences) return;
    try {
      this.preferences = await dataPreferences.getPreferences(context, this.PREF_NAME);
    } catch (err) {
      console.error('CacheManager init failed:', err);
    }
  }

  public async put(key: string, value: string): Promise<void> {
    if (!this.preferences) return;
    await this.preferences.put(key, value);
    await this.preferences.flush();
  }

  public async get(key: string): Promise<string> {
    if (!this.preferences) return '';
    const val = await this.preferences.get(key, '');
    return val as string;
  }
}
