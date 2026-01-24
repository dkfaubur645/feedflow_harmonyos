import { ImageViewerParam } from '../model/Models';

@Component
export struct ImageViewerView {
  @Consume('pathStack') pathStack: NavPathStack;
  @State imageUrl: string = "";
  
  // Transform states for Pan & Zoom
  @State imgScale: number = 1.0;
  @State lastScale: number = 1.0;
  @State imgOffsetX: number = 0;
  @State imgOffsetY: number = 0;
  @State lastOffsetX: number = 0;
  @State lastOffsetY: number = 0;
  @State isLoading: boolean = true;

  aboutToAppear() {
    const params = this.pathStack.getParamByName('ImageViewerView')[0] as ImageViewerParam;
    if (params && params.url) {
      this.imageUrl = params.url;
    }
  }

  build() {
    NavDestination() {
      Stack() {
        // Full screen black background
        Rect().width('100%').height('100%').fill(Color.Black)
        
        // The Image with gestures
        Image(this.imageUrl)
          .width('100%')
          .height('100%')
          .objectFit(ImageFit.Contain)
          .scale({ x: this.imgScale, y: this.imgScale })
          .translate({ x: this.imgOffsetX, y: this.imgOffsetY })
          .onComplete(() => {
            this.isLoading = false;
          })
          .onError(() => {
            this.isLoading = false;
          })
          .gesture(
            GestureGroup(GestureMode.Parallel,
              // Pinch Zoom
              PinchGesture({ fingers: 2 })
                .onActionUpdate((event: PinchGestureEvent) => {
                  this.imgScale = this.lastScale * event.scale;
                })
                .onActionEnd(() => {
                  this.lastScale = this.imgScale;
                  if (this.imgScale < 1) {
                    this.imgScale = 1;
                    this.lastScale = 1;
                  }
                }),
              // Pan Move
              PanGesture({ fingers: 1 })
                .onActionUpdate((event: PanGestureEvent) => {
                  this.imgOffsetX = this.lastOffsetX + event.offsetX;
                  this.imgOffsetY = this.lastOffsetY + event.offsetY;
                })
                .onActionEnd(() => {
                  this.lastOffsetX = this.imgOffsetX;
                  this.lastOffsetY = this.imgOffsetY;
                }),
              // Single tap to go back
              TapGesture({ count: 1 })
                .onAction(() => {
                  this.pathStack.pop();
                })
            )
          )

        if (this.isLoading) {
          LoadingProgress()
            .width(60)
            .height(60)
            .color(Color.White)
        }
      }
      .width('100%')
      .height('100%')
    }
    .hideTitleBar(true)
  }
}
