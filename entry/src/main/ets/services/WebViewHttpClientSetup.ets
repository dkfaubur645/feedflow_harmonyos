/**
 * WebViewHttpClientSetup.ets
 * 
 * This component sets up the hidden WebView for Cloudflare bypass.
 * Must be placed at the top level of the build method (outside Navigation)
 * to ensure proper lifecycle management and WebView functionality.
 * 
 * USAGE:
 * 1. Add <WebViewHttpClientSetup /> to your main page's build() method at top level
 * 2. The WebView will automatically initialize and be ready for API calls
 * 3. LinuxDoService will automatically use WebView fetch when available
 */

import { webview } from '@kit.ArkWeb';
import { WebViewHttpClient, WebViewNativeBridge } from '../services/LinuxDoService';

@Component
export struct WebViewHttpClientSetup {
  // WebView controller must be created synchronously with the component
  private controller: webview.WebviewController = new webview.WebviewController();
  private bridge: WebViewNativeBridge = new WebViewNativeBridge();
  @State private isReady: boolean = false;

  aboutToAppear(): void {
    // Pre-initialize webview settings
    try {
      webview.WebviewController.setWebDebuggingAccess(true); // Enable for debugging, disable in production
      console.info('[WebViewSetup] aboutToAppear - WebView initialized');
    } catch (e) {
      console.warn('[WebViewSetup] Could not enable web debugging:', String(e));
    }
  }

  aboutToDisappear(): void {
    // Clean up resources when component is about to disappear
    try {
      // Clean up WebView resources
      // Note: deleteJavaScriptProxy is not available in current API version
      console.info('[WebViewSetup] aboutToDisappear - Cleaned up WebView resources');
    } catch (e) {
      console.warn('[WebViewSetup] Error during cleanup:', String(e));
    }
  }

  build() {
    // Hidden WebView - minimal size but still functional
    // This component should be placed at the top level of the build method
    Stack() {
      Web({ src: 'https://linux.do/', controller: this.controller })
        .width(1)
        .height(1)
        .opacity(0)
        .javaScriptAccess(true)
        .domStorageAccess(true)
        .databaseAccess(true)
        .onControllerAttached(() => {
          console.info('[WebViewSetup] Controller attached');
          this.setupBridge();
        })
        .onPageEnd((event) => {
          console.info('[WebViewSetup] Page loaded:', event.url);
          if (!this.isReady) {
            this.finalizeSetup();
          }
        })
        .onErrorReceive((event) => {
          console.error('[WebViewSetup] Error:', event.error.getErrorInfo());
        })
        .onConsole((event) => {
          // Optional: capture console.log from WebView for debugging
          console.info('[WebView Console]', event.message.getMessage());
          return false;
        })
    }
    .width(1)
    .height(1)
    .opacity(0)
  }

  private setupBridge(): void {
    try {
      // Register the native bridge for JavaScript callbacks
      this.controller.registerJavaScriptProxy(
        this.bridge,
        'NativeBridge',
        ['onFetchResult']
      );
      console.info('[WebViewSetup] JavaScript proxy registered');
      
      // Refresh to apply the bridge
      this.controller.refresh();
    } catch (e) {
      console.error('[WebViewSetup] Failed to register JS proxy:', String(e));
    }
  }

  private finalizeSetup(): void {
    // Initialize the singleton client with this controller
    WebViewHttpClient.getInstance().initialize(this.controller);
    this.isReady = true;
    console.info('[WebViewSetup] WebViewHttpClient initialized and ready');
  }
}


/**
 * Global Cloudflare Challenge Manager - Singleton to coordinate challenge display
 */
export class CloudflareChallengeManager {
  private static instance: CloudflareChallengeManager | null = null;
  private showChallengeCallback: ((url: string) => void) | null = null;
  private challengeCompleteCallbacks: Array<() => void> = [];

  private constructor() {}

  static getInstance(): CloudflareChallengeManager {
    if (!CloudflareChallengeManager.instance) {
      CloudflareChallengeManager.instance = new CloudflareChallengeManager();
    }
    return CloudflareChallengeManager.instance;
  }

  /**
   * Register callback to show challenge UI (called from Index.ets)
   */
  registerShowChallengeCallback(callback: (url: string) => void): void {
    this.showChallengeCallback = callback;
  }

  /**
   * Trigger challenge display (called when CLOUDFLARE_BLOCKED detected)
   */
  triggerChallenge(url: string = 'https://linux.do/'): void {
    console.info('[ChallengeManager] Triggering challenge for:', url);
    if (this.showChallengeCallback) {
      this.showChallengeCallback(url);
    }
  }

  /**
   * Register a callback to be notified when challenge completes
   */
  onChallengeComplete(callback: () => void): void {
    this.challengeCompleteCallbacks.push(callback);
  }

  /**
   * Remove a challenge complete callback
   */
  offChallengeComplete(callback: () => void): void {
    this.challengeCompleteCallbacks = this.challengeCompleteCallbacks.filter(cb => cb !== callback);
  }

  /**
   * Notify all listeners that challenge is complete
   */
  notifyChallengeComplete(): void {
    console.info('[ChallengeManager] Challenge complete, notifying listeners');
    for (const callback of this.challengeCompleteCallbacks) {
      try {
        callback();
      } catch (e) {
        console.error('[ChallengeManager] Callback error:', String(e));
      }
    }
  }
}

/**
 * CloudflareChallengeView - Full screen overlay for manual Cloudflare challenge completion
 * Place this in Index.ets alongside WebViewHttpClientSetup
 */
@Component
export struct CloudflareChallengeView {
  private controller: webview.WebviewController = new webview.WebviewController();
  private bridge: WebViewNativeBridge = new WebViewNativeBridge();
  @Link @Watch('onShowChange') showChallenge: boolean;
  @State challengeUrl: string = 'https://linux.do/';
  @State isLoading: boolean = true;
  @State challengePassed: boolean = false;

  onShowChange(): void {
    if (this.showChallenge) {
      this.isLoading = true;
      this.challengePassed = false;
    }
  }

  build() {
    if (this.showChallenge) {
      Column() {
        // Semi-transparent overlay background
        Stack() {
          // Dark overlay
          Column()
            .width('100%')
            .height('100%')
            .backgroundColor('#80000000')

          // Challenge dialog
          Column({ space: 0 }) {
            // Header
            Row() {
              Text('🛡️ Security Verification')
                .fontSize(18)
                .fontWeight(FontWeight.Bold)
                .fontColor('#ffffff')

              Blank()

              Button({ type: ButtonType.Circle }) {
                Text('✕')
                  .fontSize(18)
                  .fontColor('#ffffff')
              }
              .width(36)
              .height(36)
              .backgroundColor('#ff4444')
              .onClick(() => {
                this.closeChallenge(false);
              })
            }
            .width('100%')
            .padding({ left: 16, right: 16, top: 12, bottom: 12 })
            .backgroundColor('#333333')

            // Instructions
            Text('Please complete the security check below to continue browsing.')
              .fontSize(14)
              .fontColor('#888888')
              .padding({ left: 16, right: 16, top: 8, bottom: 8 })
              .width('100%')
              .backgroundColor('#2a2a2a')

            // WebView for challenge
            Stack() {
              Web({ src: this.challengeUrl, controller: this.controller })
                .width('100%')
                .height(450)
                .javaScriptAccess(true)
                .domStorageAccess(true)
                .databaseAccess(true)
                .onControllerAttached(() => {
                  console.info('[ChallengeView] Controller attached');
                  try {
                    this.controller.registerJavaScriptProxy(
                      this.bridge,
                      'NativeBridge',
                      ['onFetchResult']
                    );
                    this.controller.refresh();
                  } catch (e) {
                    console.error('[ChallengeView] Failed to setup bridge:', String(e));
                  }
                })
                .onPageBegin(() => {
                  this.isLoading = true;
                })
                .onPageEnd((event) => {
                  this.isLoading = false;
                  console.info('[ChallengeView] Page loaded:', event.url);
                  // Auto-detect if challenge is complete
                  this.checkChallengeStatus(event.url);
                })
                .onErrorReceive((event) => {
                  console.error('[ChallengeView] Error:', event.error.getErrorInfo());
                  this.isLoading = false;
                })

              if (this.isLoading) {
                Column() {
                  LoadingProgress()
                    .width(40)
                    .height(40)
                    .color('#ffffff')
                  Text('Loading...')
                    .fontSize(14)
                    .fontColor('#888888')
                    .margin({ top: 12 })
                }
                .width('100%')
                .height('100%')
                .justifyContent(FlexAlign.Center)
                .backgroundColor('#1a1a1a')
              }
            }

            // Done button
            Row({ space: 12 }) {
              Button('Retry')
                .fontSize(16)
                .fontColor('#ffffff')
                .backgroundColor('#666666')
                .width('40%')
                .height(48)
                .onClick(() => {
                  try {
                    this.controller.refresh();
                  } catch (e) {
                    console.error('[ChallengeView] Refresh failed:', String(e));
                  }
                })

              Button(this.challengePassed ? '✓ Continue' : 'Done')
                .fontSize(16)
                .fontColor('#ffffff')
                .backgroundColor(this.challengePassed ? '#4CAF50' : '#2196F3')
                .width('40%')
                .height(48)
                .onClick(() => {
                  this.closeChallenge(true);
                })
            }
            .width('100%')
            .padding(16)
            .backgroundColor('#2a2a2a')
            .justifyContent(FlexAlign.Center)
          }
          .width('95%')
          .borderRadius(12)
          .clip(true)
          .backgroundColor('#1a1a1a')
        }
        .width('100%')
        .height('100%')
      }
      .width('100%')
      .height('100%')
      .position({ x: 0, y: 0 })
      .zIndex(1000)
    }
  }

  /**
   * Set the challenge URL
   */
  setChallengeUrl(url: string): void {
    this.challengeUrl = url;
  }

  private checkChallengeStatus(url: string): void {
    // If URL doesn't contain challenge indicators, likely passed
    const isChallengePage = url.includes('challenge') ||
                            url.includes('cdn-cgi') ||
                            url.includes('_cf_chl') ||
                            url.includes('ray_id');

    if (!isChallengePage && url.includes('linux.do')) {
      console.info('[ChallengeView] Challenge appears to be passed');
      this.challengePassed = true;

      // Re-initialize WebViewHttpClient with this controller that has valid cookies
      WebViewHttpClient.getInstance().initialize(this.controller);
    }
  }

  private async closeChallenge(success: boolean): Promise<void> {
    try {
      if (success) {
        // Extract and apply cookies
        const cookies = webview.WebCookieManager.fetchCookieSync(this.challengeUrl);
        console.info('[ChallengeView] Extracted cookies:', cookies ? cookies.substring(0, 100) + '...' : 'none');

        // Re-initialize the HTTP client with this controller
        WebViewHttpClient.getInstance().initialize(this.controller);

        // Notify manager that challenge is complete
        CloudflareChallengeManager.getInstance().notifyChallengeComplete();
      }
    } catch (e) {
      console.error('[ChallengeView] Failed to extract cookies:', String(e));
    }

    this.showChallenge = false;
  }
}


/**
 * EXAMPLE: How to use in your main page
 * 
 * @Entry
 * @Component
 * struct MainPage {
 *   build() {
 *     Column() {
 *       // Hidden WebView setup - place at top level (outside Navigation)
 *       WebViewHttpClientSetup()
 *       
 *       // Your actual UI with Navigation
 *       Navigation(this.pathStack) {
 *         // Your app content
 *       }
 *     }
 *   }
 * }
 * 
 * // In your forum list or wherever you call LinuxDoService:
 * const service = new LinuxDoService();
 * // WebView fetch is enabled by default
 * // To disable: service.setUseWebViewFetch(false);
 * const threads = await service.fetchCategoryThreads(community, 1);
 */