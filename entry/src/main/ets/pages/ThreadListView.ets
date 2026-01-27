import { Community, IForumService, Thread, User, ThreadDetailParam } from '../model/Models';
import { AvatarView } from '../components/AvatarView';
import { DatabaseManager } from '../database/DatabaseManager';
import { PrefetchManager } from '../utils/PrefetchManager';
import { CloudflareChallengeManager } from '../services/WebViewHttpClientSetup';
import promptAction from '@ohos.promptAction';
import { L } from '../services/AppSettings';

@Component
export struct ThreadListView {
  @Consume('pathStack') pathStack: NavPathStack;
  @Prop community: Community;
  @Prop service: IForumService;
  @State threads: Thread[] = [];
  @State isLoading: boolean = true;
  @State page: number = 1;
  @State isRefreshing: boolean = false;
  @State isLocal: boolean = false;
  @State hasMore: boolean = true;
  private scroller: Scroller = new Scroller();
  private challengeCompleteCallback: () => void = () => {};

  aboutToAppear() {
    // Register for Cloudflare challenge completion to auto-retry
    this.challengeCompleteCallback = () => {
      console.info('[S003] Cloudflare challenge complete, retrying...');
      this.loadData(true);
    };
    CloudflareChallengeManager.getInstance().onChallengeComplete(this.challengeCompleteCallback);

    this.loadInitialData();
  }

  aboutToDisappear() {
    // Unregister callback
    CloudflareChallengeManager.getInstance().offChallengeComplete(this.challengeCompleteCallback);
  }

  async loadInitialData() {
    // 1. Load Cache (Offline First)
    if (this.service && this.community) {
       const db = DatabaseManager.getInstance();
       let offlineThreads: Thread[] = [];

       // A. Load previous list snapshot
       const snapshot: Thread[] | null = await db.getCachedThreads(this.service.id, this.community.id);
       if (snapshot) {
           offlineThreads = snapshot;
       }
       
       // B. Augment with individually prefetched threads (for deep offline availability)
       const prefetched: Thread[] = await db.getPrefetchedThreads(this.service.id, this.community.id);
       for (const p of prefetched) {
           if (!offlineThreads.find(t => t.id === p.id)) {
               offlineThreads.push(p);
           }
       }

       if (offlineThreads.length > 0) {
           this.threads = offlineThreads;
           this.isLoading = false; 
           this.isLocal = true;
       }
    }
    
    // 2. Network Fetch (Refresh)
    await this.loadData(true);
  }

  async loadData(isRefresh: boolean = false) {
    if (isRefresh) {
        this.page = 1;
        this.hasMore = true;
        this.isRefreshing = true;
    }
    
    // Block redundant triggers
    if (!this.hasMore && !isRefresh) return;
    
    this.isLoading = true;

    if (this.service && this.community && this.service.fetchCategoryThreads) {
      try {
        const newThreads = await this.service.fetchCategoryThreads(this.community, this.page);
        
        if (newThreads.length === 0) {
            this.hasMore = false;
            // Don't update threads or cache if we get empty result on refresh
            if (isRefresh) {
                console.warn('[S003] Network returned empty thread list on refresh, keeping existing data');
                // Show warning toast but don't clear data
                promptAction.showToast({
                  message: L('threads_empty_retry'),
                  duration: 2000
                });
            }
        } else {
            // We have valid data
            if (isRefresh) {
                this.threads = newThreads;
                this.isLocal = false; // Fresh data
                // Save to Cache (Only Page 1)
                const db = DatabaseManager.getInstance();
                await db.saveCachedThreads(this.service.id, this.community.id, newThreads);
            } else {
                // Append for pagination
                this.threads = this.threads.concat(newThreads);
            }
        }
      } catch (e) {
        console.error('[S003] Failed to load threads', e);
        const errorMsg = String(e);
        if (errorMsg.includes("CLOUDFLARE_BLOCKED")) {
          promptAction.showToast({
            message: L('cloudflare_blocked'),
            duration: 3000
          });
          // Trigger Cloudflare challenge view
          CloudflareChallengeManager.getInstance().triggerChallenge('https://linux.do/');
        } else {
          promptAction.showToast({
            message: L('threads_load_failed'),
            duration: 3000
          });
        }
        this.hasMore = false;
      } finally {
        if (isRefresh) {
            this.isRefreshing = false;
        }
      }
    }
    this.isLoading = false;
  }

  build() {
    NavDestination() {
      Stack() {
        // BACKGROUND MATCHING S002
        Rect()
          .width('100%')
          .height('100%')
          .fill($r('app.color.forum_background'))

        Column() {
          // Custom Header (Reused Pattern from S002)
          this.CustomHeader()

          if (this.isLoading && this.threads.length === 0) {
             Column() {
               LoadingProgress().color($r('app.color.forum_accent')).width(40).height(40)
             }.height('100%').justifyContent(FlexAlign.Center)
          } else {
             // Pull to Refresh Wrapper
             Refresh({ refreshing: $$this.isRefreshing, offset: 120, friction: 100 }) {
                 List({ scroller: this.scroller }) {
                    ForEach(this.threads, (thread: Thread, index: number) => {
                      ListItem() {
                        this.ThreadRowBuilder(thread, this.service.id)
                      }
                      .onAppear(() => {
                        PrefetchManager.getInstance().prefetch(thread, this.service);
                      })
                      .onDisAppear(() => {
                        PrefetchManager.getInstance().cancelPrefetch(thread.id);
                      })
                      .onClick(() => {
                        console.info(`[S003] Navigate to Thread: ${thread.title}`);
                        const param: ThreadDetailParam = { thread: thread, service: this.service };
                        this.pathStack.pushPath({ name: 'ThreadDetailView', param: param });
                      })
                    })
                 }
                 .width('100%')
                 .layoutWeight(1)
                 .scrollBar(BarState.Auto)
                 .onReachEnd(() => {
                    // Infinite Scroll
                    // Simple throttle
                    if (!this.isLoading && !this.isRefreshing && this.hasMore) {
                        console.info('[S003] Load More Page ' + (this.page + 1));
                        this.page++;
                        this.loadData(false);
                    }
                 })
             }
             .onRefreshing(() => {
                 this.loadData(true);
             })
          }
        }
        .width('100%')
        .height('100%')

        // Multi-Action FAB Group (Bottom Right)
        Column({ space: 16 }) {
          // Scroll To Top FAB
          Button({ type: ButtonType.Circle }) {
            Text("↑")
              .fontSize(22)
              .fontColor(Color.White)
              .fontWeight(FontWeight.Bold)
          }
          .width(52)
          .height(52)
          .backgroundColor($r('app.color.forum_accent'))
          .onClick(() => {
             this.scroller.scrollToIndex(0);
          })
          .shadow({ radius: 4, color: Color.Black, offsetY: 2 })

          // Add New Thread FAB
          Button({ type: ButtonType.Circle }) {
            Text("+")
              .fontSize(28)
              .fontColor(Color.White)
              .fontWeight(FontWeight.Lighter)
              .margin({ bottom: 4 })
          }
          .width(52)
          .height(52)
          .backgroundColor($r('app.color.forum_accent'))
          .onClick(() => {
             console.info('[S003] New Thread FAB Clicked');
          })
          .shadow({ radius: 4, color: Color.Black, offsetY: 2 })
        }
        .position({ x: '82%', y: '73%' })
        .alignItems(HorizontalAlign.Center)
      }
      .alignContent(Alignment.BottomEnd)
    }
    .hideTitleBar(true)
  }

  @Builder CustomHeader() {
    Stack({ alignContent: Alignment.Center }) {
      Text(this.community ? this.community.name : 'Threads')
        .fontSize(17)
        .fontWeight(FontWeight.Bold)
        .fontColor($r('app.color.forum_text_primary'))
        .maxLines(1)
        .textOverflow({ overflow: TextOverflow.Ellipsis })
        .width('60%')
        .textAlign(TextAlign.Center)

      Row() {
        Button({ type: ButtonType.Circle }) {
          Image($r('app.media.ic_public_back'))
            .width(20).height(20)
            .fillColor($r('app.color.forum_text_primary'))
        }
        .width(40).height(40)
        .backgroundColor($r('app.color.forum_card'))
        .onClick(() => {
           console.info('[S003] Back');
           this.pathStack.pop();
        })

        Button({ type: ButtonType.Circle }) {
           Text("🏠").fontSize(20).fontColor($r('app.color.forum_text_primary')).margin({ bottom: 2 })
        }
        .width(40).height(40)
        .backgroundColor($r('app.color.forum_card'))
        .margin({ left: 8 })
        .onClick(() => {
           console.info('[S003] Home button clicked - navigating to index');
           this.pathStack.clear();
        })

        Blank()
        
        // Source Indicator (Local vs Cloud)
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
           console.info('[S003] Refresh button clicked - fetching latest threads');
           this.loadData(true);
        })
      }
      .width('100%')
      .padding({ left: 16, right: 16 })
    }
    .height(50)
    .width('100%')
    .backgroundColor($r('app.color.forum_background'))
  }

  @Builder ThreadRowBuilder(thread: Thread, serviceId: string) {
    Column({ space: 4 }) {
      // Meta Row
      Row() {
        // Show author name only if:
        // 1. Not RSS service, OR
        // 2. RSS service but community is NOT hacker_podcast or ruanyifeng (i.e., show for oreilly)
        if (!(serviceId === 'rss' && (thread.community.id === 'hacker_podcast' || thread.community.id === 'ruanyifeng'))) {
          Text("@" + thread.author.username)
            .fontSize(11)
            .fontWeight(FontWeight.Medium)
            .fontColor($r('app.color.forum_text_secondary'))
        }

        Blank()

        Row({ space: 8 }) { 
           // Comments
           Row({ space: 2 }) {
             Text("💬").fontSize(10)
             Text(thread.commentCount.toString())
               .fontSize(11)
               .fontColor($r('app.color.forum_text_secondary'))
           }
        }
      }
      .width('100%')
      .alignItems(VerticalAlign.Center)

      // Title
      Text(thread.title)
        .fontSize(15)
        .fontWeight(FontWeight.Medium)
        .fontColor($r('app.color.forum_text_primary'))
        .maxLines(2)
        .textOverflow({ overflow: TextOverflow.Ellipsis })
        .textAlign(TextAlign.Start)

      // Divider
      Divider()
        .color($r('app.color.forum_border'))
        .strokeWidth(1)
        .margin({ top: 4 })
    }
    .padding({ top: 6, bottom: 6, left: 16, right: 16 })
    .backgroundColor($r('app.color.forum_background'))
    .width('100%')
    .alignItems(HorizontalAlign.Start)
  }
}
