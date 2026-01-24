import { DatabaseManager } from '../database/DatabaseManager';
import { L } from '../services/AppSettings';
import promptAction from '@ohos.promptAction';

@Component
export struct SettingsView {
  @Consume('pathStack') pathStack: NavPathStack;
  @State geminiKey: string = '';
  
  aboutToAppear() {
    this.loadKey();
  }
  
  async loadKey() {
    const key = await DatabaseManager.getInstance().getSetting('gemini_api_key');
    if (key) {
      this.geminiKey = key;
    }
  }
  
  async saveKey() {
    await DatabaseManager.getInstance().saveSetting('gemini_api_key', this.geminiKey);
    promptAction.showToast({ message: L('credentials_saved'), duration: 2000 });
    this.pathStack.pop();
  }

  build() {
    NavDestination() {
      Column() {
        // Header
        Row() {
          Button(L('cancel'))
            .type(ButtonType.Normal)
            .fontColor($r('app.color.forum_accent'))
            .fontSize(17)
            .backgroundColor(Color.Transparent)
            .onClick(() => {
              this.pathStack.pop();
            })
          
          Blank()
          
          Text(L('settings'))
            .fontSize(17)
            .fontWeight(FontWeight.Bold)
            .fontColor($r('app.color.forum_text_primary'))
          
          Blank()
          
          Button(L('save'))
            .type(ButtonType.Normal)
            .fontColor($r('app.color.forum_accent'))
            .fontSize(17)
            .fontWeight(FontWeight.Bold)
            .backgroundColor(Color.Transparent)
            .onClick(() => {
              this.saveKey();
            })
        }
        .width('100%')
        .height(56)
        .padding({ left: 16, right: 16 })
        .backgroundColor($r('app.color.forum_card'))
        
        // Content
        List() {
          ListItemGroup({ header: this.SectionHeader(L('gemini_api_key')), footer: this.SectionFooter(L('api_key_note')) }) {
            ListItem() {
               TextInput({ text: this.geminiKey, placeholder: L('enter_api_key') })
                  .type(InputType.Password)
                  .fontSize(17)
                  .fontColor($r('app.color.forum_text_primary'))
                  .placeholderColor($r('app.color.forum_text_secondary'))
                  .backgroundColor(Color.Transparent)
                  .height(44)
                  .width('100%')
                  .padding({ left: 16, right: 16 })
                  .onChange((value) => { this.geminiKey = value; })
            }
            .backgroundColor($r('app.color.forum_card'))
          }
          .borderRadius(10)
          .margin({ top: 20 })
        }
        .width('100%')
        .layoutWeight(1)
        .padding({ left: 16, right: 16 })
      }
      .width('100%')
      .height('100%')
      .backgroundColor($r('app.color.forum_background'))
    }
    .hideTitleBar(true)
  }
  
  @Builder SectionHeader(text: string) {
    Text(text)
      .fontSize(15)
      .fontColor($r('app.color.forum_text_secondary'))
      .margin({ top: 10, bottom: 10, left: 16 })
  }

  @Builder SectionFooter(text: string) {
    Text(text)
      .fontSize(13)
      .fontColor($r('app.color.forum_text_secondary'))
      .margin({ top: 10, left: 16, right: 16 })
  }
}
