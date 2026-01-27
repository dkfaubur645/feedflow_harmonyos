import { AvatarView } from '../components/AvatarView';
import { IForumService, Community, Thread, ThreadDetailParam } from '../model/Models';
import { ForumManager } from '../model/ForumManager';
import { LoginView } from './LoginView';
import { CommunitiesView } from './CommunitiesView';
import { ThreadListView } from './ThreadListView';
import { ThreadDetailView } from './ThreadDetailView';
import { ImageViewerView } from './ImageViewerView';
import { WebVerificationView } from './WebVerificationView';
import { BookmarksView } from './BookmarksView';
import { AISummaryView } from './AISummaryView';
import { SettingsView } from './SettingsView';
import { AppSettings, L } from '../services/AppSettings';
import { DatabaseManager } from '../database/DatabaseManager';
import common from '@ohos.app.ability.common';
import ConfigurationConstant from '@ohos.app.ability.ConfigurationConstant';
import { WebViewHttpClientSetup, CloudflareChallengeView, CloudflareChallengeManager } from '../services/WebViewHttpClientSetup';

@Entry
@Component
struct Index {
  @State services: IForumService[] = [];
  @State isDarkMode: boolean = true;
  @State currentLanguage: string = 'en';
  @State selectCommunityText: string = '';
  @State showCloudflareChallenge: boolean = false;
  @State challengeUrl: string = 'https://linux.do/';

  @Provide('pathStack') pathStack: NavPathStack = new NavPathStack();

  aboutToAppear() {
    this.initApp();
  }
  
  async initApp() {
    // Database is already initialized by EntryAbility, no need to re-initialize
    
    // Initialize settings
    await AppSettings.getInstance().init();
    this.isDarkMode = AppSettings.getInstance().isDarkMode;
    this.currentLanguage = AppSettings.getInstance().currentLanguage;
    this.selectCommunityText = L('select_community');
    
    // Register Cloudflare challenge callback
    CloudflareChallengeManager.getInstance().registerShowChallengeCallback((url: string) => {
      console.info('[Index] Showing Cloudflare challenge for:', url);
      this.challengeUrl = url;
      this.showCloudflareChallenge = true;
    });

    // Apply initial theme
    try {
      const appContext = this.getUIContext().getHostContext()?.getApplicationContext();
      if (appContext) {
        appContext.setColorMode(
            this.isDarkMode ? ConfigurationConstant.ColorMode.COLOR_MODE_DARK : ConfigurationConstant.ColorMode.COLOR_MODE_LIGHT
        );
      }
    } catch (err) {
      console.error('Failed to set color mode:', err);
    }
    
    // Load services
    this.services = ForumManager.getAllServices();
  }

  private getService(param: Object): IForumService {
    return param as IForumService;
  }

  private getCommunity(param: Object): Community {
    let p = param as Record<string, Object>;
    return p['community'] as Community;
  }

  private getServiceFromRecord(param: Object): IForumService {
    let p = param as Record<string, Object>;
    return p['service'] as IForumService;
  }

  async toggleDarkMode() {
    this.isDarkMode = !this.isDarkMode;
    await AppSettings.getInstance().setDarkMode(this.isDarkMode);
    
    // Apply to system
    try {
      const appContext = this.getUIContext().getHostContext()?.getApplicationContext();
      if (appContext) {
        appContext.setColorMode(
            this.isDarkMode ? ConfigurationConstant.ColorMode.COLOR_MODE_DARK : ConfigurationConstant.ColorMode.COLOR_MODE_LIGHT
        );
      }
    } catch (err) {
      console.error('Failed to set color mode:', err);
    }
    
    console.info(`[F003] Dark Mode: ${this.isDarkMode}`);
  }
  
  async toggleLanguage() {
    this.currentLanguage = this.currentLanguage === 'en' ? 'zh' : 'en';
    await AppSettings.getInstance().setLanguage(this.currentLanguage);
    this.selectCommunityText = L('select_community');
    console.info(`[F002] Language: ${this.currentLanguage}`);
  }

  build() {
    // WebViewHttpClientSetup must be placed at the top level outside Navigation
    // to ensure proper lifecycle management and WebView functionality
    Stack() {
      Column() {
        // Hidden WebView setup for Cloudflare bypass - TOP LEVEL placement
        WebViewHttpClientSetup()

        // Main navigation and UI content
        Navigation(this.pathStack) {
        Stack() {
          // BACKGROUND LAYER
          Rect()
            .width('100%')
            .height('100%')
            .fill($r('app.color.forum_background'))

          // MAIN CONTENT (Header + Grid)
          Column({ space: 24 }) {
            // TITLE
            Text(this.selectCommunityText)
              .id(this.currentLanguage)
              .fontSize(22)
              .fontWeight(FontWeight.Bold)
              .fontColor($r('app.color.forum_text_primary'))
              .margin({ top: 80 })

            // LIBRARY GRID
            Grid() {
              ForEach(this.services, (service: IForumService) => {
                GridItem() {
                  Column({ space: 16 }) {
                    AvatarView({ urlOrName: service.logo, avatarSize: 40, isLogo: true })
                    Text(service.name)
                      .fontSize(17)
                      .fontWeight(FontWeight.Medium)
                      .fontColor($r('app.color.forum_text_primary'))
                  }
                  .width('100%')
                  .padding({ top: 32, bottom: 32 })
                  .justifyContent(FlexAlign.Center)
                  .backgroundColor($r('app.color.forum_card'))
                  .borderRadius(16)
                  .border({ width: 1, color: $r('app.color.forum_border') })
                }
                .onClick(() => {
                  console.info(`[F001] Selected service: ${service.name}`);
                  this.pathStack.pushPath({ name: 'CommunitiesView', param: service });
                })
              })
            }
            .columnsTemplate('1fr 1fr')
            .columnsGap(16)
            .rowsGap(16)
            .padding({ left: 16, right: 16 })
            .layoutWeight(1)
          }
          .width('100%')
          .height('100%')
          .alignItems(HorizontalAlign.Center)

          // TOOLBAR
          Row() {
            // Leading Group
            Row({ space: 4 }) {
              // Login Button
              Stack({ alignContent: Alignment.Center }) {
                Image($r('app.media.ic_person_fill'))
                  .width(24).height(24)
                  .fillColor($r('app.color.forum_text_primary'))
              }
              .width(44).height(44)
              .onClick(() => {
                console.info('[F008] Open Login Page');
                this.pathStack.pushPath({ name: 'LoginView' });
              })

              // Settings Button
              Stack({ alignContent: Alignment.Center }) {
                Image($r('app.media.ic_key_fill'))
                  .width(24).height(24)
                  .fillColor($r('app.color.forum_text_primary'))
              }
              .width(44).height(44)
              .onClick(() => {
                console.info('[F009] Open Settings Page');
                this.pathStack.pushPath({ name: 'SettingsView' });
              })

              // Bookmarks Button
              Stack({ alignContent: Alignment.Center }) {
                Image($r('app.media.ic_bookmark_fill'))
                  .width(24).height(24)
                  .fillColor($r('app.color.forum_text_primary'))
              }
              .width(44).height(44)
              .onClick(() => {
                console.info('[F010] Open Bookmarks Page');
                this.pathStack.pushPath({ name: 'BookmarksView' });
              })
            }

            Blank()

            // Trailing Group
            Row({ space: 4 }) {
              // Theme Toggle
              Stack({ alignContent: Alignment.Center }) {
                Image(this.isDarkMode ? $r('app.media.ic_sun_max_fill') : $r('app.media.ic_moon_fill'))
                  .width(24).height(24)
                  .fillColor($r('app.color.forum_text_primary'))
              }
              .width(44).height(44)
              .onClick(() => {
                this.toggleDarkMode();
              })

              // Language Toggle
              Stack({ alignContent: Alignment.Center }) {
                Text(this.currentLanguage === 'zh' ? 'EN' : '中')
                  .fontSize(14)
                  .fontWeight(FontWeight.Medium)
                  .fontColor($r('app.color.forum_text_primary'))
                  .padding({
                    left: 8,
                    right: 8,
                    top: 4,
                    bottom: 4
                  })
                  .backgroundColor($r('app.color.forum_border'))
                  .borderRadius(4)
              }
              .width(44).height(44)
              .onClick(() => {
                this.toggleLanguage();
              })
            }
          }
          .width('100%')
          .padding({
            left: 16,
            right: 16,
            top: 12,
            bottom: 12
          })
          .justifyContent(FlexAlign.SpaceBetween)
          .backgroundColor($r('app.color.forum_card'))
        }
        .align(Alignment.Top)
        .width('100%')
        .height('100%')
      }
      .hideTitleBar(true)
      .mode(NavigationMode.Stack)
      .navDestination(this.PagesMap)
      .layoutWeight(1)
    }
    .width('100%')
    .height('100%')

    // Cloudflare challenge overlay - shows on top of everything when needed
    CloudflareChallengeView({
      showChallenge: $showCloudflareChallenge
    })
  }
  .width('100%')
  .height('100%')
}

  @Builder PagesMap(name: string, param: Object) {
    if (name === 'CommunitiesView') {
      CommunitiesView({ service: this.getService(param) })
    } else if (name === 'ThreadListView') {
        ThreadListView({ community: this.getCommunity(param), service: this.getServiceFromRecord(param) })
    } else if (name === 'ThreadDetailView') {
        ThreadDetailView({ 
          thread: (param as Record<string, Object>)['thread'] as Thread, 
          service: (param as Record<string, Object>)['service'] as IForumService 
        })
    } else if (name === 'ImageViewerView') {
        ImageViewerView()
    } else if (name === 'WebVerificationView') {
        WebVerificationView()
    } else if (name === 'AISummaryView') {
        AISummaryView({ 
            threadId: (param as Record<string, Object>)['threadId'] as string,
            content: (param as Record<string, Object>)['content'] as string
        })
    } else if (name === 'LoginView') {
        LoginView()
    } else if (name === 'BookmarksView') {
        BookmarksView()
    } else if (name === 'SettingsView') {
        SettingsView()
    }
  }
}