@Component
export struct AvatarView {
  @Prop urlOrName: string | Resource;
  @Prop avatarSize: number = 40;
  @Prop isLogo: boolean = false; // Set to true for logos/icons to avoid circular clipping

  build() {
    Stack() {
      if (typeof this.urlOrName === 'string' && (this.urlOrName.startsWith('http') || this.urlOrName.startsWith('https'))) {
        // URL-based image (user avatars or remote logos)
        Image(this.urlOrName)
          .width(this.avatarSize)
          .height(this.avatarSize)
          .borderRadius(this.isLogo ? 8 : this.avatarSize / 2) // Square corners for logos, circular for avatars
          .objectFit(ImageFit.Cover)
          .alt($r('app.media.rss')) // Fallback
      } else {
        // Resource-based image (local SVG logos/icons)
        Image(this.urlOrName)
          .width(this.avatarSize)
          .height(this.avatarSize)
          .borderRadius(this.isLogo ? 8 : this.avatarSize / 2) // Square corners for logos, circular for avatars
          .objectFit(ImageFit.Contain) // Use Contain for logos to preserve aspect ratio
      }
    }
    .width(this.avatarSize)
    .height(this.avatarSize)
  }
}
