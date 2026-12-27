import { common } from '@kit.AbilityKit';
import { DownloadProgress } from '../model/Types';
import { formatSize } from '../model/Formatters';
import { ThemePalette } from '../theme/ThemeTokens';
import { AppStore } from '../services/AppStore';
import {
  previewLocalFile,
  saveLocalFileToUserPicker,
  shareLocalFile,
} from '../services/PlatformService';

@Component
export struct DownloadsView {
  @Prop palette: ThemePalette;
  @Prop downloads: DownloadProgress[] = [];
  @Prop showBackButton: boolean = false;
  @Prop constrainWidth: boolean = false;

  onBack: () => void = () => {};

  private store: AppStore = AppStore.getInstance();

  private hasCompletedDownloads(): boolean {
    for (let i = 0; i < this.downloads.length; i++) {
      const d = this.downloads[i];
      if (d.status === 'completed' && (d.localPath || d.localUri)) {
        return true;
      }
    }
    return false;
  }

  private getFileName(item: DownloadProgress): string {
    const first = item.transfer.items && item.transfer.items.length > 0
      ? item.transfer.items[0]
      : undefined;
    return first?.name || item.transfer.originalFileName || 'Unknown';
  }

  private getMimeType(item: DownloadProgress): string | null {
    const first = item.transfer.items && item.transfer.items.length > 0
      ? item.transfer.items[0]
      : undefined;
    return first?.mimeType || item.transfer.contentType || null;
  }

  private async handlePreview(item: DownloadProgress): Promise<void> {
    if (!item.localPath) {
      this.store.showToast('文件尚未下载完成');
      return;
    }
    const context = this.getUIContext().getHostContext() as common.UIAbilityContext;
    try {
      await previewLocalFile(context, item.localPath, this.getFileName(item), this.getMimeType(item));
    } catch {
      this.store.showToast('无法使用系统预览打开该文件');
    }
  }

  private async handleSaveToFiles(item: DownloadProgress): Promise<void> {
    if (!item.localPath) {
      this.store.showToast('文件尚未下载完成');
      return;
    }
    const context = this.getUIContext().getHostContext() as common.UIAbilityContext;
    try {
      const saved = await saveLocalFileToUserPicker(
        context,
        item.localPath,
        this.getFileName(item)
      );
      if (saved) {
        this.store.showToast('已保存到文件管理');
      }
    } catch {
      this.store.showToast('保存文件失败');
    }
  }

  private async handleShare(item: DownloadProgress): Promise<void> {
    if (!item.localPath) {
      this.store.showToast('文件尚未下载完成');
      return;
    }
    const context = this.getUIContext().getHostContext() as common.UIAbilityContext;
    try {
      await shareLocalFile(context, item.localPath, this.getFileName(item), this.getMimeType(item));
    } catch (err) {
      const msg = err instanceof Error ? err.message : '';
      if (!msg.toLowerCase().includes('cancel')) {
        this.store.showToast('分享失败');
      }
    }
  }

  build() {
    Column() {
      // Header
      Row({ space: 8 }) {
        if (this.showBackButton) {
          Button({ type: ButtonType.Normal, stateEffect: true }) {
            Image($r('app.media.ic_back'))
              .width(22)
              .height(22)
              .fillColor(this.palette.textPrimary)
          }
          .width(38)
          .height(38)
          .borderRadius(8)
          .backgroundColor(Color.Transparent)
          .onClick(() => {
            this.onBack();
          })
        }

        Text('下载')
          .fontSize(17)
          .fontWeight(FontWeight.Medium)
          .fontColor(this.palette.textPrimary)
          .layoutWeight(1)

        if (this.hasCompletedDownloads()) {
          Button({ type: ButtonType.Normal, stateEffect: true }) {
            Text('清除已完成')
              .fontSize(13)
              .fontWeight(FontWeight.Medium)
              .fontColor(this.palette.accent)
          }
          .height(34)
          .padding({ left: 10, right: 10 })
          .borderRadius(8)
          .backgroundColor(Color.Transparent)
          .onClick(() => {
            this.store.clearCompletedDownloads();
          })
        }
      }
      .width('100%')
      .height(54)
      .padding({ left: 12, right: 12 })
      .backgroundColor(this.palette.bgSurface)
      .border({ width: { bottom: 1 }, color: this.palette.borderSubtle })

      if (this.downloads.length === 0) {
        Column({ space: 14 }) {
          Image($r('app.media.ic_download'))
            .width(48)
            .height(48)
            .fillColor(this.palette.textMuted)
          Text('暂无下载记录')
            .fontSize(15)
            .fontColor(this.palette.textMuted)
        }
        .layoutWeight(1)
        .width('100%')
        .justifyContent(FlexAlign.Center)
        .alignItems(HorizontalAlign.Center)
      } else {
        Column() {
          List({ space: 8 }) {
            ForEach(
              this.downloads,
              (item: DownloadProgress) => {
                ListItem() {
                  Row({ space: 12 }) {
                    Image(
                      item.status === 'completed'
                        ? $r('app.media.ic_check_circle')
                        : item.status === 'failed'
                          ? $r('app.media.ic_alert_circle')
                          : $r('app.media.ic_download')
                    )
                      .width(24)
                      .height(24)
                      .fillColor(
                        item.status === 'completed'
                          ? this.palette.success
                          : item.status === 'failed'
                            ? this.palette.danger
                            : this.palette.accent
                      )

                    Column({ space: 3 }) {
                      Text(this.getFileName(item))
                        .fontSize(14)
                        .fontWeight(FontWeight.Medium)
                        .fontColor(this.palette.textPrimary)
                        .maxLines(1)
                        .textOverflow({ overflow: TextOverflow.Ellipsis })

                      Text(
                        item.status === 'downloading'
                          ? `下载中... ${item.progress}%`
                          : item.status === 'completed'
                            ? `下载完成 · ${formatSize(item.transfer.totalSize)}`
                            : '下载失败'
                      )
                        .fontSize(12)
                        .fontColor(this.palette.textSecondary)

                      if (item.status === 'downloading') {
                        Progress({ value: item.progress, total: 100, type: ProgressType.Linear })
                          .width('100%')
                          .height(3)
                          .color(this.palette.accent)
                          .backgroundColor(this.palette.bgElevated)
                          .margin({ top: 4 })
                      }
                    }
                    .layoutWeight(1)
                    .alignItems(HorizontalAlign.Start)

                    if (item.status === 'completed') {
                      Button({ type: ButtonType.Normal, stateEffect: true }) {
                        Image($r('app.media.ic_open'))
                          .width(19)
                          .height(19)
                          .fillColor(this.palette.textPrimary)
                      }
                      .width(34)
                      .height(34)
                      .borderRadius(8)
                      .backgroundColor(Color.Transparent)
                      .onClick(() => {
                        void this.handlePreview(item);
                      })

                      Button({ type: ButtonType.Normal, stateEffect: true }) {
                        Image($r('app.media.ic_folder'))
                          .width(19)
                          .height(19)
                          .fillColor(this.palette.textPrimary)
                      }
                      .width(34)
                      .height(34)
                      .borderRadius(8)
                      .backgroundColor(Color.Transparent)
                      .onClick(() => {
                        void this.handleSaveToFiles(item);
                      })

                      Button({ type: ButtonType.Normal, stateEffect: true }) {
                        Image($r('app.media.ic_share'))
                          .width(19)
                          .height(19)
                          .fillColor(this.palette.textPrimary)
                      }
                      .width(34)
                      .height(34)
                      .borderRadius(8)
                      .backgroundColor(Color.Transparent)
                      .onClick(() => {
                        void this.handleShare(item);
                      })
                    } else if (item.status === 'failed') {
                      Button({ type: ButtonType.Normal, stateEffect: true }) {
                        Image($r('app.media.ic_refresh'))
                          .width(19)
                          .height(19)
                          .fillColor(this.palette.accent)
                      }
                      .width(34)
                      .height(34)
                      .borderRadius(8)
                      .backgroundColor(Color.Transparent)
                      .onClick(() => {
                        this.store.startDownload(item.transfer);
                      })
                    }

                    Button({ type: ButtonType.Normal, stateEffect: true }) {
                      Image($r('app.media.ic_close'))
                        .width(18)
                        .height(18)
                        .fillColor(this.palette.textMuted)
                    }
                    .width(32)
                    .height(32)
                    .borderRadius(8)
                    .backgroundColor(Color.Transparent)
                    .onClick(() => {
                      this.store.removeDownload(item.sessionId);
                    })
                  }
                  .width('100%')
                  .padding(12)
                  .backgroundColor(this.palette.bgSurface)
                  .borderRadius(10)
                }
              },
              (item: DownloadProgress) => `${item.sessionId}_${item.status}_${item.progress}`
            )
          }
          .width('100%')
          .height('100%')
          .padding(16)
        }
        .layoutWeight(1)
        .width('100%')
        .constraintSize(this.constrainWidth ? { maxWidth: 720 } : {})
      }
    }
    .width('100%')
    .height('100%')
    .alignItems(HorizontalAlign.Center)
    .backgroundColor(this.palette.bgPrimary)
  }
}
