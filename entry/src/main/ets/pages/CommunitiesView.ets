import { Community, IForumService } from '../model/Models';
import { DatabaseManager } from '../database/DatabaseManager';
import { ForumManager } from '../model/ForumManager';
import promptAction from '@ohos.promptAction';
import { L } from '../services/AppSettings';

interface NavPathStackParam {
  community: Community;
  service: IForumService;
}

@Component
export struct CommunitiesView {
  @Consume('pathStack') pathStack: NavPathStack;
  @Prop service: IForumService;
  // State for list
  @State communities: Community[] = [];
  @State isLoading: boolean = true;
  @State isLocal: boolean = false;
  @State isBlocked: boolean = false;

  private currentService: IForumService | null = null;

  aboutToAppear() {
    // Re-acquire the service instance from ForumManager to ensure methods are preserved
    // (NavPathStack params or @Prop might strip methods during cloning)
    if (this.service) {
      this.currentService = ForumManager.getService(this.service.id);
      if (!this.currentService) {
        this.currentService = this.service;
      }
    }
    this.loadInitialData();
  }

  async loadInitialData() {
    // 1. Load Cache
    if (this.currentService) {
      const db = DatabaseManager.getInstance();
      const cached = await db.getCommunities(this.currentService.id);
      if (cached && cached.length > 0) {
        this.communities = cached;
        this.isLoading = false;
        this.isLocal = true;
      }
    }
    
    // 2. Network Fetch
    await this.loadData();
  }

  async loadData() {
    if (this.communities.length === 0) {
      this.isLoading = true;
    }
    this.isBlocked = false;
    if (this.currentService) {
      try {
        const result = await this.currentService.fetchCategories();
        this.communities = result;
        this.isLocal = false;
        
        // Save to Cache
        const db = DatabaseManager.getInstance();
        await db.saveCommunities(this.currentService.id, result);
      } catch (e) {
        console.error('[S002] Fetch communities failed', e);
        if (String(e).includes("CLOUDFLARE_BLOCKED")) {
            this.isBlocked = true;
            // Show user-friendly alert that auto-dismisses in 3 seconds
            promptAction.showToast({
              message: L('cloudflare_blocked'),
              duration: 3000
            });
        }
      }
    }
    this.isLoading = false;
  }

  build() {
    NavDestination() {
      Column() {
        // Custom Navigation Bar
        Stack({ alignContent: Alignment.Center }) {
          Text(this.service ? this.service.name : '')
            .fontSize(17)
            .fontWeight(FontWeight.Bold)
            .fontColor($r('app.color.forum_text_primary'))

          Row() {
            Button({ type: ButtonType.Circle }) {
              Image($r('app.media.ic_public_back'))
                .width(20).height(20)
                .fillColor($r('app.color.forum_text_primary'))
            }
            .width(40).height(40)
            .backgroundColor($r('app.color.forum_card'))
            .onClick(() => {
              this.pathStack.pop();
            })

            Blank()

            Text(this.isLocal ? "💾" : "☁️")
              .fontSize(16)
              .margin({ right: 12 })
              .fontColor(this.isLocal ? Color.Green : Color.Blue)

            Button({ type: ButtonType.Circle }) {
              Text("↻").fontSize(20).fontColor($r('app.color.forum_text_primary')).margin({ bottom: 2 })
            }
            .width(40).height(40)
            .backgroundColor($r('app.color.forum_card'))
            .onClick(() => {
              this.loadData();
            })
          }
          .width('100%')
          .padding({ left: 16, right: 16 })
        }
        .height(50)
        .width('100%')
        .backgroundColor($r('app.color.forum_background'))

        if (this.isLoading && this.communities.length === 0) {
            Column() {
                LoadingProgress().color($r('app.color.forum_accent')).width(40).height(40)
            }
            .height('100%').justifyContent(FlexAlign.Center)
        } else if (this.isBlocked && this.communities.length === 0) {
           Column({ space: 24 }) {
              Text("需要验证浏览器")
                .fontSize(18)
                .fontWeight(FontWeight.Bold)
                .fontColor(Color.White)
              
              Text("检测到 Cloudflare 防化墙。请点击下方按钮完成验证后重试。")
                .fontSize(14)
                .fontColor($r('app.color.forum_text_secondary'))
                .textAlign(TextAlign.Center)
                .padding({ left: 32, right: 32 })

              Button("开启验证门户")
                .backgroundColor($r('app.color.forum_accent'))
                .onClick(() => {
                   this.pathStack.pushPath({ name: 'WebVerificationView' });
                })
           }
           .layoutWeight(1)
           .width('100%')
           .justifyContent(FlexAlign.Center)
        } else {
          List() {
            ForEach(this.communities, (community: Community) => {
              ListItem() {
                Column() {
                  Text(community.name)
                    .fontSize(16)
                    .fontWeight(FontWeight.Bold)
                    .fontColor($r('app.color.forum_text_primary'))
                    .width('100%')
                    .padding({ top: 16, bottom: 16 })
                  
                  Divider().color($r('app.color.forum_border')).strokeWidth(1)
                }
                .width('100%')
                .padding({ left: 16, right: 16 })
                .backgroundColor($r('app.color.forum_background'))
              }
              .onClick(() => {
                 const navParam: NavPathStackParam = { community: community, service: this.service };
                 this.pathStack.pushPath({ name: 'ThreadListView', param: navParam });
              })
            })
          }
          .width('100%')
          .layoutWeight(1)
          .backgroundColor($r('app.color.forum_background'))
        }
      }
      .width('100%')
      .height('100%')
      .backgroundColor($r('app.color.forum_background'))
    }
    .hideTitleBar(true)
  }
}
