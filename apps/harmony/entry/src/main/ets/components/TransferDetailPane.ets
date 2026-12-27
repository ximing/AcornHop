import { common } from '@kit.AbilityKit';
import { TransferItem, TransferSession } from '../model/Types';
import { formatSize, formatTransferRelativeTime, isImageMimeType } from '../model/Formatters';
import { ThemePalette } from '../theme/ThemeTokens';
import { AppStore } from '../services/AppStore';
import { copyTextToClipboard, shareLocalFile, shareTextOrLink } from '../services/PlatformService';

@Component
export struct TransferDetailPane {
  @Prop @Watch('onTransferChanged') transfer: TransferSession | null = null;
  @Prop palette: ThemePalette;
  @Prop isModal: boolean = false;
  @Prop socketConnected: boolean = false;
  @Prop serverUrl: string = '';

  onClose: () => void = () => {};
  onDownload: (transfer: TransferSession) => void = () => {};
  onDelete: (transfer: TransferSession) => void = () => {};
  onShowQr: (url: string) => void = () => {};

  @State imageUrl: string = '';
  @State loadingImage: boolean = false;
  @State sharing: boolean = false;
  @State inlineQrUrl: string = '';

  private store: AppStore = AppStore.getInstance();

  aboutToAppear(): void {
    this.loadImageForCurrentTransfer();
  }

  private onTransferChanged(): void {
    this.inlineQrUrl = '';
    this.loadImageForCurrentTransfer();
  }

  private getFirstItem(): TransferItem | undefined {
    if (this.transfer && this.transfer.items && this.transfer.items.length > 0) {
      return this.transfer.items[0];
    }
    return undefined;
  }

  private loadImageForCurrentTransfer(): void {
    const t = this.transfer;
    const first = this.getFirstItem();
    if (!t || !first || first.type === 'text' || !isImageMimeType(first.mimeType)) {
      this.imageUrl = '';
      this.loadingImage = false;
      return;
    }
    if (first.storageType === 's3') {
      const cached = this.store.getCachedDownloadUrl(t.id);
      if (cached) {
        this.imageUrl = cached;
        this.loadingImage = false;
        return;
      }
      this.imageUrl = '';
      this.loadingImage = true;
      const targetId = t.id;
      this.store
        .getTransferDownloadUrl(targetId)
        .then((url: string) => {
          if (this.transfer?.id === targetId) {
            this.imageUrl = url;
            this.loadingImage = false;
          }
        })
        .catch(() => {
          if (this.transfer?.id === targetId) {
            this.imageUrl = '';
            this.loadingImage = false;
          }
        });
    } else if (first.storageType === 'db' && first.content) {
      this.imageUrl = first.content;
      this.loadingImage = false;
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
    if (!this.transfer) {
      return;
    }
    try {
      const res = await this.store.getTransferExternalLink(this.transfer.id);
      if (!res.url) {
        this.store.showToast('暂无可用外链');
        return;
      }
      await copyTextToClipboard(res.url);
      this.store.showToast('外链已复制');
    } catch {
      this.store.showToast('获取外链失败');
    }
  }

  private async handleShowQr(): Promise<void> {
    if (!this.transfer) {
      return;
    }
    try {
      const url = await this.store.getTransferDownloadUrl(this.transfer.id, true);
      if (!url) {
        this.store.showToast('暂无下载链接');
        return;
      }
      if (this.isModal) {
        this.onShowQr(url);
      } else {
        this.inlineQrUrl = this.inlineQrUrl.length > 0 ? '' : url;
      }
    } catch {
      this.store.showToast('获取下载链接失败');
    }
  }

  private async handleShare(): Promise<void> {
    if (!this.transfer || this.sharing) {
      return;
    }
    const first = this.getFirstItem();
    if (!first) {
      return;
    }
    const context = this.getUIContext().getHostContext() as common.UIAbilityContext;
    this.sharing = true;
    try {
      if (first.type === 'text' && first.content) {
        await shareTextOrLink(context, first.content, 'Zen Send');
        return;
      }
      const localPath = await this.store.ensureDownloadedLocalPath(this.transfer);
      if (!localPath) {
        this.store.showToast('准备分享文件失败');
        return;
      }
      await shareLocalFile(
        context,
        localPath,
        first.name || this.transfer.originalFileName || 'file',
        first.mimeType
      );
    } catch (err) {
      const msg = err instanceof Error ? err.message : '';
      if (!msg.toLowerCase().includes('cancel')) {
        this.store.showToast('分享失败');
      }
    } finally {
      this.sharing = false;
    }
  }

  @Builder
  private ActionIconButton(
    icon: Resource,
    label: string,
    tint: string,
    onAction: () => void
  ) {
    Column({ space: 4 }) {
      Button({ type: ButtonType.Normal, stateEffect: true }) {
        Image(icon)
          .width(20)
          .height(20)
          .fillColor(tint)
      }
      .width(44)
      .height(44)
      .borderRadius(10)
      .backgroundColor(this.palette.bgElevated)
      .onClick(() => {
        onAction();
      })

      if (!this.isModal) {
        Text(label)
          .fontSize(11)
          .fontColor(this.palette.textSecondary)
      }
    }
    .alignItems(HorizontalAlign.Center)
  }

  build() {
    if (!this.transfer || !this.getFirstItem()) {
      // Split-pane empty inspector state on foldable / tablet
      Column({ space: 14 }) {
        Image($r('app.media.ic_transfer'))
          .width(40)
          .height(40)
          .fillColor(this.palette.textMuted)
        Text('选择一条传输记录查看详情')
          .fontSize(15)
          .fontWeight(FontWeight.Medium)
          .fontColor(this.palette.textPrimary)
        Row({ space: 8 }) {
          Circle()
            .width(8)
            .height(8)
            .fill(this.socketConnected ? this.palette.success : this.palette.danger)
          Text(this.socketConnected ? '实时同步已连接' : '等待重新连接')
            .fontSize(13)
            .fontColor(this.palette.textSecondary)
        }
        if (this.serverUrl.length > 0) {
          Text(this.serverUrl)
            .fontSize(12)
            .fontColor(this.palette.textMuted)
        }
      }
      .width('100%')
      .height('100%')
      .justifyContent(FlexAlign.Center)
      .alignItems(HorizontalAlign.Center)
      .backgroundColor(this.palette.bgPrimary)
      .padding(24)
    } else {
      Column() {
        // Header bar
        Row({ space: 12 }) {
          Column({ space: 2 }) {
            Text(
              this.getFirstItem()!.type === 'text'
                ? (this.getFirstItem()!.content || 'Text').slice(0, 60)
                : this.getFirstItem()!.name || this.transfer.originalFileName || 'File'
            )
              .fontSize(16)
              .fontWeight(FontWeight.Medium)
              .fontColor(this.palette.textPrimary)
              .maxLines(1)
              .textOverflow({ overflow: TextOverflow.Ellipsis })
            Text(
              `${this.getFirstItem()!.type === 'text' ? 'Text' : formatSize(this.getFirstItem()!.size || this.transfer.totalSize)} · ${formatTransferRelativeTime(this.transfer.createdAt)}`
            )
              .fontSize(12)
              .fontColor(this.palette.textSecondary)
          }
          .layoutWeight(1)
          .alignItems(HorizontalAlign.Start)

          if (this.isModal) {
            Button({ type: ButtonType.Normal, stateEffect: true }) {
              Image($r('app.media.ic_close'))
                .width(20)
                .height(20)
                .fillColor(this.palette.textPrimary)
            }
            .width(36)
            .height(36)
            .borderRadius(8)
            .backgroundColor(Color.Transparent)
            .onClick(() => {
              this.onClose();
            })
          }
        }
        .width('100%')
        .padding({ left: 16, right: 16, top: 14, bottom: 14 })
        .border({ width: { bottom: 1 }, color: this.palette.borderSubtle })

        // Main preview content
        Scroll() {
          Column({ space: 16 }) {
            if (this.getFirstItem()!.type === 'text') {
              Text(this.getFirstItem()!.content || '')
                .fontSize(15)
                .lineHeight(24)
                .fontColor(this.palette.textPrimary)
                .copyOption(CopyOptions.LocalDevice)
                .width('100%')
            } else if (isImageMimeType(this.getFirstItem()!.mimeType)) {
              if (this.loadingImage) {
                Column() {
                  LoadingProgress()
                    .width(36)
                    .height(36)
                    .color(this.palette.accent)
                }
                .width('100%')
                .height(240)
                .justifyContent(FlexAlign.Center)
                .alignItems(HorizontalAlign.Center)
              } else if (this.imageUrl.length > 0) {
                Image(this.imageUrl)
                  .width('100%')
                  .constraintSize({ maxHeight: this.isModal ? 320 : 480 })
                  .objectFit(ImageFit.Contain)
                  .borderRadius(10)
              } else {
                Column({ space: 8 }) {
                  Image($r('app.media.ic_image'))
                    .width(48)
                    .height(48)
                    .fillColor(this.palette.textSecondary)
                  Text(this.getFirstItem()!.name || 'Image')
                    .fontSize(15)
                    .fontWeight(FontWeight.Medium)
                    .fontColor(this.palette.textPrimary)
                  Text(formatSize(this.getFirstItem()!.size || this.transfer.totalSize))
                    .fontSize(12)
                    .fontColor(this.palette.textSecondary)
                }
                .width('100%')
                .padding({ top: 36, bottom: 36 })
                .alignItems(HorizontalAlign.Center)
              }
            } else {
              Column({ space: 10 }) {
                Stack() {
                  Image($r('app.media.ic_file'))
                    .width(36)
                    .height(36)
                    .fillColor(this.palette.accent)
                }
                .width(72)
                .height(72)
                .borderRadius(16)
                .backgroundColor(this.palette.accentSoft)

                Text(this.getFirstItem()!.name || this.transfer.originalFileName || 'File')
                  .fontSize(16)
                  .fontWeight(FontWeight.Medium)
                  .fontColor(this.palette.textPrimary)
                  .textAlign(TextAlign.Center)

                Text(formatSize(this.getFirstItem()!.size || this.transfer.totalSize))
                  .fontSize(13)
                  .fontColor(this.palette.textSecondary)

                if (this.getFirstItem()!.mimeType) {
                  Text(this.getFirstItem()!.mimeType!)
                    .fontSize(12)
                    .fontColor(this.palette.textMuted)
                }
              }
              .width('100%')
              .padding({ top: 36, bottom: 36 })
              .alignItems(HorizontalAlign.Center)
            }

            // Inline QR code on large screens when toggled
            if (!this.isModal && this.inlineQrUrl.length > 0) {
              Column({ space: 10 }) {
                Text('扫码下载')
                  .fontSize(14)
                  .fontWeight(FontWeight.Medium)
                  .fontColor(this.palette.textPrimary)
                Column() {
                  QRCode(this.inlineQrUrl)
                    .width(180)
                    .height(180)
                    .color('#000000')
                    .backgroundColor('#FFFFFF')
                }
                .padding(14)
                .backgroundColor('#FFFFFF')
                .borderRadius(12)
              }
              .width('100%')
              .padding(16)
              .backgroundColor(this.palette.bgElevated)
              .borderRadius(12)
              .alignItems(HorizontalAlign.Center)
            }
          }
          .width('100%')
          .padding(16)
        }
        .layoutWeight(1)
        .width('100%')
        .align(Alignment.TopStart)
        .scrollBar(BarState.Auto)

        // Bottom actions toolbar
        Row() {
          if (this.getFirstItem()!.type === 'text') {
            this.ActionIconButton(
              $r('app.media.ic_copy'),
              '复制',
              this.palette.accent,
              () => {
                void this.handleCopyText();
              }
            )
          } else {
            this.ActionIconButton(
              $r('app.media.ic_download'),
              '下载',
              this.palette.accent,
              () => {
                if (this.transfer) {
                  this.onDownload(this.transfer);
                }
              }
            )
          }

          if (this.getFirstItem()!.type !== 'text' && this.getFirstItem()!.storageType === 's3') {
            this.ActionIconButton(
              $r('app.media.ic_qr'),
              '二维码',
              this.palette.textSecondary,
              () => {
                void this.handleShowQr();
              }
            )
          }

          this.ActionIconButton(
            $r('app.media.ic_share'),
            this.sharing ? '准备中' : '分享',
            this.palette.textSecondary,
            () => {
              void this.handleShare();
            }
          )

          this.ActionIconButton(
            $r('app.media.ic_link'),
            '外链',
            this.palette.textSecondary,
            () => {
              void this.handleCopyLink();
            }
          )

          this.ActionIconButton(
            $r('app.media.ic_trash'),
            '删除',
            this.palette.danger,
            () => {
              if (this.transfer) {
                this.onDelete(this.transfer);
              }
            }
          )
        }
        .width('100%')
        .justifyContent(FlexAlign.SpaceAround)
        .padding({ left: 16, right: 16, top: 14, bottom: 16 })
        .border({ width: { top: 1 }, color: this.palette.borderSubtle })
      }
      .width('100%')
      .height(this.isModal ? 'auto' : '100%')
      .constraintSize(this.isModal ? { maxHeight: '82%' } : {})
      .backgroundColor(this.palette.bgSurface)
      .borderRadius(this.isModal ? { topLeft: 20, topRight: 20 } : 0)
    }
  }
}
