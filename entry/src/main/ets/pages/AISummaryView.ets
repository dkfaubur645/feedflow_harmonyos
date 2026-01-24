import { GeminiService } from '../services/GeminiService';
import { DatabaseManager } from '../database/DatabaseManager';
import { AppSettings, L } from '../services/AppSettings';
// import textToSpeech from '@ohos.ai.textToSpeech';

@Component
export struct AISummaryView {
  @Consume('pathStack') pathStack: NavPathStack; // Consume pathStack for navigation
  @Prop threadId: string;
  @Prop content: string;
  
  @State summary: string = "";
  @State isLoading: boolean = true;
  @State hasError: boolean = false;
  @State isCached: boolean = false;
  @State isSpeaking: boolean = false;
  
  private geminiService = new GeminiService();
  private ttsEngine: Object | null = null;
  
  aboutToAppear() {
    this.createTTSEngine();
    this.generateSummary(false);
  }
  
  aboutToDisappear() {
    if (this.ttsEngine) {
        // Cleanup
    }
  }
  
  async createTTSEngine() {
    try {
       // TTS init stub
    } catch (e) {
       console.error('[TTS] Init failed', e);
    }
  }

  async generateSummary(forceRefresh: boolean) {
    this.isLoading = true;
    this.hasError = false;
    this.isCached = false;
    
    // Check cache
    if (!forceRefresh) {
        const cached = await DatabaseManager.getInstance().getSummary(this.threadId);
        if (cached) {
            this.summary = cached;
            this.isCached = true;
            this.isLoading = false;
            return;
        }
    }
    
    // Generate
    const result = await this.geminiService.generateSummary(this.content);
    
    // Check if it's an error message (heuristic)
    if (result.startsWith(L('failed_summary')) || result.startsWith(L('check_api_key'))) {
        this.summary = result;
        this.hasError = true;
    } else {
        this.summary = result;
        await DatabaseManager.getInstance().saveSummary(this.threadId, this.summary);
    }
    
    this.isLoading = false;
  }

  build() {
    NavDestination() {
      Column() {
        // Header
        Row() {
          // Speak Button 
          if (!this.isLoading && !this.hasError) {
               Button({ type: ButtonType.Normal }) {
                   Text(this.isSpeaking ? "🔊" : "🔈").fontSize(20)
               }
               .width(44).height(44)
               .backgroundColor(Color.Transparent)
               .onClick(() => {
                   this.isSpeaking = !this.isSpeaking;
               })
          } else {
              Blank().width(44)
          }
          
          Text(L('ai_assistant'))
            .fontSize(17)
            .fontWeight(FontWeight.Bold)
            .fontColor($r('app.color.forum_text_primary'))
            .layoutWeight(1)
            .textAlign(TextAlign.Center)
            
          Button({ type: ButtonType.Normal }) {
               Text("✖️").fontSize(18).fontColor($r('app.color.forum_text_secondary'))
          }
          .width(44).height(44)
          .backgroundColor(Color.Transparent)
          .onClick(() => {
              this.pathStack.pop(); // Pop instead of showSummary=false
          })
        }
        .width('100%')
        .height(56)
        .padding({ left: 16, right: 16 })
        .backgroundColor($r('app.color.forum_card'))
        
        // Content
        if (this.isLoading) {
          Column({ space: 16 }) {
             LoadingProgress()
              .width(40)
              .height(40)
              .color($r('app.color.forum_accent'))
             Text(L('gemini_analyzing'))
              .fontSize(15)
              .fontColor($r('app.color.forum_text_secondary'))
          }
          .width('100%')
          .layoutWeight(1)
          .justifyContent(FlexAlign.Center)
        } else if (this.hasError) {
          Column({ space: 16 }) {
             Text("⚠️")
               .fontSize(48)
             Text(this.summary)
               .fontSize(15)
               .textAlign(TextAlign.Center)
               .fontColor($r('app.color.forum_text_secondary'))
               .padding({ left: 32, right: 32 })
             
             Button(L('try_again'))
               .onClick(() => this.generateSummary(true))
          }
          .width('100%')
          .layoutWeight(1)
          .justifyContent(FlexAlign.Center)
        } else {
          Scroll() {
              Column({ space: 16 }) {
                  Row() {
                      Text(L('gemini_summary'))
                        .fontSize(20)
                        .fontWeight(FontWeight.Bold)
                        .fontColor($r('app.color.forum_accent'))
                      
                      Blank()
                      
                      if (this.isCached) {
                          Text(L('cached'))
                            .fontSize(12)
                            .fontColor($r('app.color.forum_text_secondary'))
                            .backgroundColor($r('app.color.forum_card'))
                            .padding(4)
                            .borderRadius(4)
                      }
                  }
                  .width('100%')
                  
                  Text(this.summary)
                      .fontSize(16)
                      .fontColor($r('app.color.forum_text_primary'))
                      .lineHeight(24)
                  
                  Divider().color($r('app.color.forum_border'))
                  
                  Row() {
                      Text("Generated by Google Gemini")
                        .fontSize(12)
                        .fontColor($r('app.color.forum_text_secondary'))
                      
                      Blank()
                      
                      Button(L('refresh'))
                        .height(28)
                        .fontSize(12)
                        .fontColor($r('app.color.forum_accent'))
                        .backgroundColor(Color.Transparent)
                        .border({ width: 1, color: $r('app.color.forum_accent') })
                        .borderRadius(14)
                        .onClick(() => this.generateSummary(true))
                  }
                  .width('100%')
              }
              .padding(16)
          }
          .layoutWeight(1)
          .width('100%')
        }
      }
      .width('100%')
      .height('100%')
      .backgroundColor($r('app.color.forum_background'))
    }
    .hideTitleBar(true)
  }
}
