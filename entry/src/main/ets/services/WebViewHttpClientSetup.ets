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
 * ALTERNATIVE: If you need to show the WebView for manual Cloudflare challenge
 * (e.g., if there's a CAPTCHA that requires user interaction)
 */
@Component
export struct CloudflareChallengeView {
  private controller: webview.WebviewController = new webview.WebviewController();
  private bridge: WebViewNativeBridge = new WebViewNativeBridge();
  @State showWebView: boolean = false;
  @State challengeUrl: string = 'https://linux.do/';
  onChallengeComplete?: () => void;

  build() {
    Column() {
      if (this.showWebView) {
        Column() {
          Row() {
            Text('Complete the security check')
              .fontSize(16)
              .fontWeight(FontWeight.Medium)
            
            Blank()
            
            Button('Done')
              .onClick(() => {
                this.extractCookiesAndClose();
              })
          }
          .width('100%')
          .padding(12)
          .backgroundColor('#f5f5f5')

          Web({ src: this.challengeUrl, controller: this.controller })
            .width('100%')
            .height(400)
            .javaScriptAccess(true)
            .domStorageAccess(true)
            .onControllerAttached(() => {
              this.controller.registerJavaScriptProxy(
                this.bridge,
                'NativeBridge',
                ['onFetchResult']
              );
              this.controller.refresh();
            })
            .onPageEnd((event) => {
              console.info('[ChallengeView] Page loaded:', event.url);
              // Auto-detect if challenge is complete (no challenge page)
              if (!event.url.includes('challenge') && !event.url.includes('cdn-cgi')) {
                // Challenge likely complete
                this.extractCookiesAndClose();
              }
            })
        }
        .width('100%')
        .borderRadius(8)
        .clip(true)
      }
    }
  }

  /**
   * Show the WebView for manual challenge completion
   */
  showChallenge(url?: string): void {
    if (url) {
      this.challengeUrl = url;
    }
    this.showWebView = true;
  }

  private async extractCookiesAndClose(): Promise<void> {
    try {
      // Get cookies from WebCookieManager
      const cookies = webview.WebCookieManager.fetchCookieSync(this.challengeUrl);
      console.info('[ChallengeView] Extracted cookies:', cookies.substring(0, 100) + '...');
      
      // Initialize the HTTP client with this controller
      WebViewHttpClient.getInstance().initialize(this.controller);
      
      this.showWebView = false;
      
      if (this.onChallengeComplete) {
        this.onChallengeComplete();
      }
    } catch (e) {
      console.error('[ChallengeView] Failed to extract cookies:', String(e));
    }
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