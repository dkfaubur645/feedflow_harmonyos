import webview from '@ohos.web.webview';
import { DatabaseManager } from '../database/DatabaseManager';
import promptAction from '@ohos.promptAction';
import { L } from '../services/AppSettings';

@Component
export struct WebVerificationView {
  @Consume('pathStack') pathStack: NavPathStack;
  @State srcUrl: string = "https://linux.do";
  @State siteId: string = "linux_do";
  @State pageTitle: string = "验证浏览器";
  @State isLoading: boolean = true;
  
  aboutToAppear() {
    console.info(`[WebVerify] aboutToAppear called`);
    const params = this.pathStack.getParamByName('WebVerificationView') as Record<string, string>[];
    if (params && params.length > 0) {
       const lastParam = params[params.length - 1];
       if (lastParam['siteId']) this.siteId = lastParam['siteId'];
       if (lastParam['url']) this.srcUrl = lastParam['url'];
       console.info(`[WebVerify] Params loaded - siteId: ${this.siteId}, url: ${this.srcUrl}`);
    }
  }

  // Custom UA for Cloudflare: Desktop Safari on macOS - often trusted more than mobile
  private static readonly USER_AGENT = "Mozilla/5.0 (Macintosh; Intel Mac OS X 14_2) AppleWebKit/605.1.15 (KHTML, like Gecko) Version/17.2 Safari/605.1.15";
  
  controller: webview.WebviewController = new webview.WebviewController();

  build() {
    NavDestination() {
      Column() {
        // Navigation Header - ensure it's above WebView with explicit zIndex
        Row() {
          // Finish button (left) - Made larger for better touch target
          Button(L('done'))
            .type(ButtonType.Normal)
            .fontColor($r('app.color.forum_accent'))
            .fontSize(17)
            .backgroundColor(Color.Transparent)
            .height(44)
            .padding({ left: 8, right: 8 })
            .onClick(() => {
                console.info(`[WebVerify] ===== Finish button TAPPED =====`);
                this.captureAndFinish();
            })
          
          Blank()
          
          // Title (center)
          Text(this.pageTitle)
            .fontSize(17)
            .fontWeight(FontWeight.Bold)
            .fontColor(Color.White)
          
          Blank()
          
          // Refresh button (right) - Made larger for better touch target
          Button(L('refresh'))
            .type(ButtonType.Normal)
            .fontColor($r('app.color.forum_accent'))
            .fontSize(17)
            .backgroundColor(Color.Transparent)
            .height(44)
            .padding({ left: 8, right: 8 })
            .onClick(() => {
                console.info(`[WebVerify] Refresh button tapped`);
                this.controller.refresh();
            })
        }
        .width('100%')
        .height(50)
        .padding({ left: 16, right: 16 })
        .backgroundColor($r('app.color.forum_background'))
        .zIndex(100)

        // Loading indicator
        if (this.isLoading) {
          Row() {
            LoadingProgress()
              .width(20)
              .height(20)
              .color($r('app.color.forum_accent'))
            Text(L('loading'))
              .fontSize(12)
              .fontColor($r('app.color.forum_text_secondary'))
              .margin({ left: 8 })
          }
          .width('100%')
          .height(30)
          .justifyContent(FlexAlign.Center)
          .backgroundColor($r('app.color.forum_card'))
        }

        // The Web View with improved settings for Cloudflare
        Web({ src: this.srcUrl, controller: this.controller })
          .width('100%')
          .layoutWeight(1)
          .domStorageAccess(true)
          .javaScriptAccess(true)
          .fileAccess(true)
          .imageAccess(true)
          .mediaPlayGestureAccess(true)
          .mixedMode(MixedMode.All)
          .cacheMode(CacheMode.Default)
          .onControllerAttached(() => {
             console.info(`[WebVerify] Controller attached, setting UA`);
             this.controller.setCustomUserAgent(WebVerificationView.USER_AGENT);
          })
          .onPageBegin(() => {
             this.isLoading = true;
             console.info(`[WebVerify] Page loading started`);
          })
          .onPageEnd(() => {
             this.isLoading = false;
             // Get the actual page title
             try {
               this.pageTitle = this.controller.getTitle() || "验证浏览器";
             } catch (e) {
               this.pageTitle = "验证浏览器";
             }
             console.info(`[WebVerify] Page loaded: ${this.pageTitle}`);
          })
          .onErrorReceive((event) => {
             console.error(`[WebVerify] Error: ${event?.error?.getErrorCode()} - ${event?.error?.getErrorInfo()}`);
          })

        // Usage Note
        Column() {
          Text(L('steps'))
            .fontSize(14)
            .fontWeight(FontWeight.Bold)
            .fontColor(Color.White)
            .width('100%')
          Text(L('verify_step_1'))
            .fontSize(12)
            .fontColor($r('app.color.forum_text_secondary'))
            .width('100%')
            .margin({ top: 4 })
          Text(L('verify_step_2'))
            .fontSize(12)
            .fontColor($r('app.color.forum_text_secondary'))
            .width('100%')
            .margin({ top: 4 })
          Text(L('verify_step_3'))
            .fontSize(12)
            .fontColor($r('app.color.forum_accent'))
            .fontWeight(FontWeight.Bold)
            .width('100%')
            .margin({ top: 4 })
        }
        .padding(16)
        .backgroundColor($r('app.color.forum_card'))
        .width('100%')
      }
      .width('100%')
      .height('100%')
      .backgroundColor($r('app.color.forum_background'))
    }
    .hideTitleBar(true)
  }

  async captureAndFinish() {
    console.info(`[WebVerify] ========== captureAndFinish START ==========`);
    try {
      console.info(`[WebVerify] siteId: ${this.siteId}`);
      console.info(`[WebVerify] srcUrl: ${this.srcUrl}`);
      
      // Extract domain for cookie retrieval
      const urlMatch = this.srcUrl.match(/^(https?:\/\/[^\/]+)/);
      const domain = urlMatch ? urlMatch[1] : this.srcUrl;
      console.info(`[WebVerify] Domain: ${domain}`);
      
      // Try to get cookies from the domain
      let cookies = webview.WebCookieManager.getCookie(domain);
      console.info(`[WebVerify] getCookie(${domain}) returned: ${cookies ? cookies.length + ' chars' : 'null/empty'}`);
      
      if (cookies && cookies.length > 0) {
        console.info(`[WebVerify] Cookie content: ${cookies.substring(0, 300)}${cookies.length > 300 ? '...' : ''}`);
        
        // Check if we have the critical cf_clearance cookie
        if (cookies.indexOf('cf_clearance') !== -1) {
          console.info(`[WebVerify] ✓ cf_clearance cookie FOUND`);
        } else {
          console.warn(`[WebVerify] ⚠ cf_clearance cookie NOT found - verification may not have completed`);
        }
        
        await DatabaseManager.getInstance().saveCookies(this.siteId, cookies);
        console.info(`[WebVerify] Cookies saved to database`);
        promptAction.showToast({ message: L('verify_success'), duration: 2000 });
      } else {
        console.warn(`[WebVerify] No cookies captured from domain`);
        
        // Also try the full URL as fallback
        cookies = webview.WebCookieManager.getCookie(this.srcUrl);
        console.info(`[WebVerify] Fallback getCookie(${this.srcUrl}) returned: ${cookies ? cookies.length + ' chars' : 'null/empty'}`);
        
        if (cookies && cookies.length > 0) {
          console.info(`[WebVerify] Fallback cookie content: ${cookies.substring(0, 300)}`);
          await DatabaseManager.getInstance().saveCookies(this.siteId, cookies);
          promptAction.showToast({ message: L('verify_success'), duration: 2000 });
        } else {
          promptAction.showToast({ message: L('verify_failed'), duration: 3000 });
          console.error(`[WebVerify] FAILED - no cookies captured at all`);
          return;
        }
      }
      
      console.info(`[WebVerify] ========== captureAndFinish SUCCESS ==========`);
      this.pathStack.pop();
    } catch (e) {
      console.error(`[WebVerify] ========== captureAndFinish FAILED ==========`);
      console.error("[WebVerify] Exception:", String(e));
      promptAction.showToast({ message: L('save_failed'), duration: 2000 });
    }
  }
}
