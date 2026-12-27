import { TransferItem, TransferSession } from '../model/Types';
import {
  formatSize,
  formatTransferRelativeTime,
  isImageMimeType,
  isLongTextPreview,
} from '../model/Formatters';
import { ThemePalette } from '../theme/ThemeTokens';
import { AppStore } from '../services/AppStore';
import { copyTextToClipboard } from '../services/PlatformService';

@Component
export struct TransferCard {
  @Prop transfer: TransferSession;
  @Prop palette: ThemePalette;
  @Prop selected: boolean = false;
  onSelect: (transfer: TransferSession) => void = () => {};
  onDownload: (transfer: TransferSession) => void = () => {};

  @State thumbnailUrl: string = '';
  @State expanded: boolean = false;

  private store: AppStore = AppStore.getInstance();

  aboutToAppear(): void {
    this.loadThumbnailIfNeeded();
  }

  private getFirstItem(): TransferItem | undefined {
    if (this.transfer.items && this.transfer.items.length > 0) {
      return this.transfer.items[0];
    }
    return undefined;
  }

  private loadThumbnailIfNeeded(): void {
    const first = this.getFirstItem();
    if (!first || first.type === 'text' || !isImageMimeType(first.mimeType)) {
      return;
    }
    if (first.storageType === 's3') {
      const cached = this.store.getCachedDownloadUrl(this.transfer.id);
      if (cached) {
        this.thumbnailUrl = cached;
        return;
      }
      this.store
        .getTransferDownloadUrl(this.transfer.id)
        .then((url: string) => {
          if (url) {
            this.thumbnailUrl = url;
          }
        })
        .catch(() => {});
    } else if (first.storageType === 'db' && first.content) {
      if (first.content.startsWith('data:image') || first.content.startsWith('http')) {
        this.thumbnailUrl = first.content;
      }
    }
  }

  private async handleCopyText(): Promise<void> {
    const first = this.getFirstItem();
    if (!first?.content) {
      return;
    }
    try {
      await copyTextToClipboard(first.content);
      this.store.showToast('已复制到剪贴板');
    } catch {
      this.store.showToast('复制失败');
    }
  }

  private async handleCopyLink(): Promise<void> {
    try {
      const res = await this.store.getTransferExternalLink(this.transfer.id);
      if (res.url) {
        await copyTextToClipboard(res.url);
        this.store.showToast('外链已复制');
      } else {
        this.store.showToast('暂无可用外链');
      }
    } catch {
      this.store.showToast('获取外链失败');
    }
  }

  build() {
    Row({ space: 12 }) {
      // Leading icon / thumbnail
      Stack() {
        if (
          this.getFirstItem()?.type !== 'text' &&
          isImageMimeType(this.getFirstItem()?.mimeType) &&
          this.thumbnailUrl.length > 0
        ) {
          Image(this.thumbnailUrl)
            .width(42)
            .height(42)
            .borderRadius(10)
            .objectFit(ImageFit.Cover)
        } else {
          Image(
            this.getFirstItem()?.type === 'text'
              ? $r('app.media.ic_text')
              : isImageMimeType(this.getFirstItem()?.mimeType)
                ? $r('app.media.ic_image')
                : $r('app.media.ic_file')
          )
            .width(20)
            .height(20)
            .fillColor(this.palette.textSecondary)
        }
      }
      .width(42)
      .height(42)
      .borderRadius(10)
      .backgroundColor(this.palette.bgElevated)
      .clip(true)
      .alignContent(Alignment.Center)

      // Center body
      Column({ space: 3 }) {
        if (this.getFirstItem()?.type === 'text') {
          Text(this.getFirstItem()?.content || 'Text')
            .fontSize(14)
            .fontWeight(FontWeight.Medium)
            .fontColor(this.palette.textPrimary)
            .maxLines(this.expanded ? 999 : 2)
            .textOverflow({ overflow: TextOverflow.Ellipsis })
            .lineHeight(20)
            .width('100%')

          if (isLongTextPreview(this.getFirstItem()?.content)) {
            Text(this.expanded ? '收起' : '展开')
              .fontSize(12)
              .fontColor(this.palette.accent)
              .padding({ top: 2, bottom: 2 })
              .onClick(() => {
                this.expanded = !this.expanded;
              })
          }

          Text(`Text · ${formatTransferRelativeTime(this.transfer.createdAt)}`)
            .fontSize(12)
            .fontColor(this.palette.textSecondary)
        } else {
          Text(this.getFirstItem()?.name || this.transfer.originalFileName || 'File')
            .fontSize(14)
            .fontWeight(FontWeight.Medium)
            .fontColor(this.palette.textPrimary)
            .maxLines(1)
            .textOverflow({ overflow: TextOverflow.Ellipsis })
            .width('100%')

          Text(
            `${this.getFirstItem()?.size ? formatSize(this.getFirstItem()!.size) : formatSize(this.transfer.totalSize)} · ${formatTransferRelativeTime(this.transfer.createdAt)}`
          )
            .fontSize(12)
            .fontColor(this.palette.textSecondary)
        }
      }
      .layoutWeight(1)
      .alignItems(HorizontalAlign.Start)

      // Trailing quick actions
      Row({ space: 4 }) {
        if (this.getFirstItem()?.type === 'text') {
          Button({ type: ButtonType.Normal, stateEffect: true }) {
            Image($r('app.media.ic_copy'))
              .width(18)
              .height(18)
              .fillColor(this.palette.textSecondary)
          }
          .width(34)
          .height(34)
          .borderRadius(8)
          .backgroundColor(Color.Transparent)
          .onClick(() => {
            void this.handleCopyText();
          })
        } else {
          if (this.getFirstItem()?.storageType === 's3') {
            Button({ type: ButtonType.Normal, stateEffect: true }) {
              Image($r('app.media.ic_link'))
                .width(18)
                .height(18)
                .fillColor(this.palette.textSecondary)
            }
            .width(34)
            .height(34)
            .borderRadius(8)
            .backgroundColor(Color.Transparent)
            .onClick(() => {
              void this.handleCopyLink();
            })
          }

          Button({ type: ButtonType.Normal, stateEffect: true }) {
            Image($r('app.media.ic_download'))
              .width(18)
              .height(18)
              .fillColor(this.palette.textSecondary)
          }
          .width(34)
          .height(34)
          .borderRadius(8)
          .backgroundColor(Color.Transparent)
          .onClick(() => {
            this.onDownload(this.transfer);
          })
        }
      }
    }
    .width('100%')
    .padding(12)
    .backgroundColor(this.selected ? this.palette.accentSoft : this.palette.bgSurface)
    .borderRadius(12)
    .border({
      width: this.selected ? 1 : 0,
      color: this.selected ? this.palette.accent : Color.Transparent,
    })
    .alignItems(this.getFirstItem()?.type === 'text' ? VerticalAlign.Top : VerticalAlign.Center)
    .onClick(() => {
      this.onSelect(this.transfer);
    })
  }
}
