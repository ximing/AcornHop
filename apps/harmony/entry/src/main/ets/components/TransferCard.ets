import { TransferItem, TransferSession } from '../model/Types';
import { transferFileKind } from '../model/file-kind';
import {
  formatSize,
  formatRelativeTime,
  isImageMimeType,
  isLongTextPreview,
} from '../model/Formatters';
import { ThemePalette } from '../theme/ThemeTokens';
import { AppStore } from '../services/AppStore';
import { copyTextToClipboard } from '../services/PlatformService';
import { FileIcon } from './file-icon';

@Component
export struct TransferCard {
  @Prop transfer: TransferSession;
  @Prop palette: ThemePalette;
  @Prop selected: boolean = false;
  @Prop compact: boolean = false;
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

  private isText(): boolean {
    return this.getFirstItem()?.type === 'text';
  }

  @Builder
  private TypeIcon() {
    if (this.thumbnailUrl.length > 0) {
      Image(this.thumbnailUrl)
        .width(this.compact ? 36 : 44)
        .height(this.compact ? 36 : 44)
        .objectFit(ImageFit.Cover)
        .borderRadius(this.compact ? 12 : 14)
        .backgroundColor(this.palette.fileTile)
        .clip(true)
        .onError(() => {
          this.thumbnailUrl = '';
        })
    } else if (this.isText()) {
      Stack() {
        SymbolGlyph($r('sys.symbol.text_alignleft'))
          .fontSize(this.compact ? 20 : 24)
          .fontColor([this.palette.action])
      }
      .width(this.compact ? 36 : 44)
      .height(this.compact ? 36 : 44)
      .borderRadius(this.compact ? 12 : 14)
      .backgroundColor(this.palette.accentSoft)
    } else {
      FileIcon({ kind: transferFileKind(this.transfer), iconSize: this.compact ? 36 : 44 })
    }
  }

  @Builder
  private Actions() {
    Row() {
      if (!this.compact && !this.isText() && this.getFirstItem()?.storageType === 's3') {
        Button({ type: ButtonType.Circle, stateEffect: true }) {
          SymbolGlyph($r('sys.symbol.link'))
            .fontSize(19)
            .fontColor([this.palette.secondaryLabel])
        }
        .width(40)
        .height(40)
        .accessibilityText('复制外链')
        .backgroundColor(Color.Transparent)
        .onClick(() => {
          void this.handleCopyLink();
        })
      }

      Button({ type: ButtonType.Circle, stateEffect: true }) {
        SymbolGlyph(this.isText() ? $r('sys.symbol.square_and_square') : $r('sys.symbol.download'))
          .fontSize(20)
          .fontColor([this.palette.action])
      }
      .width(40)
      .height(40)
      .accessibilityText(this.isText() ? '复制文本' : '下载文件')
      .backgroundColor(this.palette.accentSoft)
      .onClick(() => {
        if (this.isText()) {
          void this.handleCopyText();
        } else {
          this.onDownload(this.transfer);
        }
      })
    }
  }

  build() {
    Row({ space: this.compact ? 8 : 12 }) {
      this.TypeIcon()
      Column({ space: 5 }) {
        if (this.isText()) {
          Text(this.getFirstItem()?.content || '文本')
            .fontSize(16)
            .fontColor(this.palette.textPrimary)
            .maxLines(this.expanded ? 999 : 3)
            .textOverflow({ overflow: TextOverflow.Ellipsis })
            .lineHeight(23)
            .width('100%')
        } else {
          Text(this.getFirstItem()?.name || this.transfer.originalFileName || '文件')
            .fontSize(16)
            .fontWeight(FontWeight.Medium)
            .fontColor(this.palette.textPrimary)
            .maxLines(2)
            .textOverflow({ overflow: TextOverflow.Ellipsis })
            .width('100%')
        }

        Row({ space: 8 }) {
          Text((this.isText() ? '文本' : formatSize(this.getFirstItem()?.size ?? this.transfer.totalSize))
            + ' · ' + formatRelativeTime(this.transfer.createdAt))
            .fontSize(this.compact ? 12 : 13)
            .fontColor(this.palette.secondaryLabel)
            .maxLines(1)
            .textOverflow({ overflow: TextOverflow.Ellipsis })
          if (this.isText() && isLongTextPreview(this.getFirstItem()?.content)) {
            Text(this.expanded ? '收起' : '展开')
              .fontSize(13)
              .fontColor(this.palette.action)
              .onClick(() => {
                this.expanded = !this.expanded;
              })
          }
        }
      }
      .layoutWeight(1)
      .alignItems(HorizontalAlign.Start)
      this.Actions()
    }
    .width('100%')
    .padding({ left: this.compact ? 10 : 14, right: this.compact ? 8 : 12, top: 16, bottom: 16 })
    .backgroundColor(this.selected ? this.palette.accentSoft : this.palette.bgSurface)
    .borderRadius(18)
    .border({
      width: 1,
      color: this.selected ? this.palette.action : Color.Transparent,
    })
    .alignItems(this.isText() ? VerticalAlign.Top : VerticalAlign.Center)
    .onClick(() => this.onSelect(this.transfer))
  }
}
