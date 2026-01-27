import { DatabaseManager } from '../database/DatabaseManager';
import { EncryptionHelper } from '../utils/EncryptionHelper';
import { ForumManager } from '../model/ForumManager';
import { WebVerificationParam } from '../model/Models';
import promptAction from '@ohos.promptAction';
import { L } from '../services/AppSettings';

@Component
export struct LoginView {
  @Consume('pathStack') pathStack: NavPathStack;
  @State selectedSiteIndex: number = 0
  @State username: string = ''
  @State password: string = ''
  @State showSitePicker: boolean = false
  
  // Data Source for Picker (Mirroring iOS ForumSite enum order)
  private sites: string[] = ['4D4Y', 'Linux.do', 'Hacker News', 'V2EX', 'RSS Feeds']

  build() {
    NavDestination() {
      Column() {
        // Custom Navigation Bar (Modal Style)
        Row() {
          // Leading: Cancel Button
          Text(L('cancel'))
            .fontSize(17)
            .fontColor($r('app.color.forum_accent')) // Standard iOS Action Color
            .onClick(() => {
               this.pathStack.pop();
               console.info("[S006] Cancel/Dismiss Sheet")
            })

          // Center: Title
          Text(L('login'))
            .fontSize(17)
            .fontWeight(FontWeight.Bold)
            .fontColor($r('app.color.forum_text_primary'))
            // Absolute center logic or flex layout
            .width('100%') 
            .textAlign(TextAlign.Center)
            .position({ x: 0 }) 
        }
        .visibility(Visibility.Hidden) 
        
        // Revised Custom Header
        Stack({ alignContent: Alignment.Center }) {
             Text(L('login'))
              .fontSize(18) 
              
             // Top Bar
             Row() {
               Text(L('cancel'))
                .fontSize(17)
                .fontColor($r('app.color.forum_accent'))
                .onClick(() => {
                   this.pathStack.pop();
                   console.info("[S006] Dismiss");
                })
               Blank()
             }
             .width('100%')
             .height(44)
             .padding({ left: 16, right: 16 })
        }
        .height(44)
        .width('100%')
        
        // Main Content
        List() {
             // Title Section (Imitating Large Title)
             ListItem() {
                Text(L('login'))
                  .fontSize(34)
                  .fontWeight(FontWeight.Bold)
                  .fontColor($r('app.color.forum_text_primary'))
                  .margin({ top: 0, bottom: 20 })
             }
             .padding({ left: 16 }) // Align with content
             .backgroundColor(Color.Transparent)

             // Section 1: Site Selection
             ListItemGroup({ header: this.SectionHeader(L('select_site')) }) {
               // ... (Existing content)
               ListItem() {
                 Row() {
                   Text(L('site'))
                     .fontSize(17)
                     .fontColor($r('app.color.forum_text_primary'))
                   
                   Blank()
                   
                   Row() {
                     Text(this.sites[this.selectedSiteIndex])
                       .fontSize(17)
                       .fontColor($r('app.color.forum_accent'))
                     Text(" >") 
                       .fontSize(17)
                       .fontColor($r('app.color.forum_text_secondary'))
                   }
                   .onClick(() => {
                     this.showSitePicker = true
                   })
                 }
                 .width('100%')
                 .height(44)
                 .padding({ left: 16, right: 16 })
               }
               .backgroundColor($r('app.color.forum_card'))
             }
             .borderRadius(10)
             .margin({ bottom: 35 })

             // Section 2: Credentials
             ListItemGroup({ header: this.SectionHeader(L('credentials')) }) {
               ListItem() {
                 TextInput({ text: this.username, placeholder: L('username') })
                   .fontSize(17)
                   .fontColor($r('app.color.forum_text_primary'))
                   .placeholderColor($r('app.color.forum_text_secondary'))
                   .backgroundColor(Color.Transparent)
                   .height(44)
                   .width('100%')
                   .padding({ left: 16, right: 16 })
                   .onChange((value) => { this.username = value; })
               }
               .backgroundColor($r('app.color.forum_card'))

               ListItem() {
                 TextInput({ text: this.password, placeholder: L('password') })
                   .type(InputType.Password)
                   .fontSize(17)
                   .fontColor($r('app.color.forum_text_primary'))
                   .placeholderColor($r('app.color.forum_text_secondary'))
                   .backgroundColor(Color.Transparent)
                   .height(44)
                   .width('100%')
                   .padding({ left: 16, right: 16 })
                   .onChange((value) => { this.password = value; })
               }
               .backgroundColor($r('app.color.forum_card'))
             }
             .borderRadius(10)
             .margin({ bottom: 35 })

             // Section 3: Action Button
             ListItemGroup() {
               ListItem() {
                  Column({ space: 12 }) {
                    Button(L('save_credentials'))
                      .fontSize(17)
                      .fontWeight(FontWeight.Medium)
                      .fontColor(Color.White)
                      .backgroundColor(this.isFormValid() ? $r('app.color.forum_accent') : Color.Gray)
                      .width('100%')
                      .height(44)
                      .type(ButtonType.Normal)
                      .onClick(() => {
                        if (this.isFormValid()) {
                          this.saveCredentials()
                        }
                      })

                    // Specific: Browser Verification for Cloudflare/Auth
                    if (this.selectedSiteIndex === 1 || this.selectedSiteIndex === 3) { // Linux.do or V2EX
                       Button(L('browser_verify'))
                        .fontSize(16)
                        .fontWeight(FontWeight.Normal)
                        .fontColor($r('app.color.forum_accent'))
                        .backgroundColor(Color.Transparent)
                        .width('100%')
                        .height(44)
                        .type(ButtonType.Normal)
                        .border({ width: 1, color: $r('app.color.forum_accent') })
                        .borderRadius(8)
                        .onClick(() => {
                            const siteId = this.selectedSiteIndex === 1 ? 'linux_do' : 'v2ex'
                            const siteUrl = this.selectedSiteIndex === 1 ? 'https://linux.do' : 'https://v2ex.com'
                            
                            // Replace current stack item with verification view to avoid deep stack
                            this.pathStack.replacePath({ 
                                name: 'WebVerificationView', 
                                param: { siteId: siteId, url: siteUrl } as WebVerificationParam
                            });
                        })
                    }
                  }
               }
               .backgroundColor(Color.Transparent)
             }
             .margin({ bottom: 35 })

             // Section 4: Note
             ListItemGroup({ header: this.SectionHeader(L('note')), footer: this.SectionFooter(L('credentials_note')) }) {
             }
        }
        .layoutWeight(1) // Take remaining space
        .backgroundColor($r('app.color.forum_background'))
        .listDirection(Axis.Vertical)
        .width('100%')
        .padding({ left: 16, right: 16 })
      }
      .width('100%')
      .height('100%')
      .backgroundColor($r('app.color.forum_background'))
    }
    .hideTitleBar(true)
    .bindSheet($$this.showSitePicker, this.SitePickerBuilder(), {
        height: SheetSize.MEDIUM,
        dragBar: true,
        backgroundColor: $r('app.color.forum_card'),
        onDisappear: () => { this.showSitePicker = false }
    })
  }

  // Component Builders for Headers/Footers
  @Builder SectionHeader(text: string) {
    Text(text)
      .fontSize(15) // .subheadline
      .fontColor($r('app.color.forum_text_secondary'))
      .margin({ top: 10, bottom: 10, left: 16 })
  }

  @Builder SectionFooter(text: string) {
    Text(text)
      .fontSize(13) // .caption
      .fontColor($r('app.color.forum_text_secondary')) // Map Gray to secondary text or specific gray
      .margin({ top: 10, left: 16, right: 16 })
  }

  @Builder SitePickerBuilder() {
    Column() {
      Text(L('select_site'))
         .fontSize(17)
         .fontWeight(FontWeight.Bold)
         .margin({ top: 16, bottom: 16 })

      List() {
        ForEach(this.sites, (item: string, index: number) => {
          ListItem() {
            Text(item)
              .fontSize(17)
              .fontColor($r('app.color.forum_text_primary'))
              .textAlign(TextAlign.Center)
              .width('100%')
              .padding({ top: 12, bottom: 12 })
          }
          .onClick(() => {
            this.selectedSiteIndex = index
            this.showSitePicker = false
          })
        })
      }
    }
  }

  // Logic
  isFormValid(): boolean {
    return this.username.length > 0 && this.password.length > 0
  }

  async saveCredentials() {
    const siteIds = ['4d4y', 'linux_do', 'hackernews', 'v2ex', 'rss'];
    const siteId = siteIds[this.selectedSiteIndex];
    
    const db = DatabaseManager.getInstance();
    // Database is already initialized by EntryAbility, no need to re-initialize
    
    const services = ForumManager.getAllServices();
    const service = services.find(s => s.id === siteId);
    
    if (service) {
       if (service.login) {
         try {
           const success = await service.login(this.username, this.password);
           if (success) {
               promptAction.showToast({ message: '登录成功', duration: 2000 });
               await db.saveCredentials(siteId, this.username, this.password);
               promptAction.showToast({ message: L('login_success'), duration: 2000 });
            } else {
               promptAction.showToast({ message: L('login_failed'), duration: 2000 });
            }
         } catch (e) {
           promptAction.showToast({ message: L('login_error'), duration: 2000 });
         }
      } else {
           promptAction.showToast({ message: L('credentials_saved'), duration: 2000 });
           promptAction.showToast({ message: '凭证已保存', duration: 2000 });
           this.pathStack.pop();
       }
    }
  }
}
