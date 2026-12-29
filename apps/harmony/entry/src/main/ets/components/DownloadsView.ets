import { common } from '@kit.AbilityKit';
import { DownloadProgress } from '../model/Types';
import { formatSize } from '../model/Formatters';
import { transferFileKind } from '../model/file-kind';
import { FileIcon } from './file-icon';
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
    return first?.name || item.transfer.originalFileName || '未命名文件';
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

  @Builder
  private FileAction(label: string, action: () => void) {
    Button(label, { type: ButtonType.Capsule, stateEffect: true })
      .layoutWeight(1)
      .height(36)
      .fontSize(14)
      .fontColor(this.palette.action)
      .backgroundColor(this.palette.accentSoft)
      .onClick(action)
  }

  @Builder
  private DownloadRow(item: DownloadProgress) {
    Column({ space: 12 }) {
      Row({ space: 12 }) {
        FileIcon({ kind: transferFileKind(item.transfer), iconSize: 40 })
        Column({ space: 5 }) {
          Text(this.getFileName(item))
            .fontSize(16)
            .fontWeight(FontWeight.Medium)
            .fontColor(this.palette.textPrimary)
            .maxLines(2)
            .textOverflow({ overflow: TextOverflow.Ellipsis })
          Row({ space: 4 }) {
            SymbolGlyph(item.status === 'completed' ? $r('sys.symbol.checkmark_circle_fill')
              : item.status === 'failed' ? $r('sys.symbol.arrow_clockwise') : $r('sys.symbol.arrow_down_circle'))
              .fontSize(14)
              .fontColor([item.status === 'failed' ? this.palette.danger : this.palette.action])
            Text(item.status === 'downloading' ? '下载中 · ' + item.progress + '%'
              : item.status === 'completed' ? '下载完成 · ' + formatSize(item.transfer.totalSize) : '下载失败')
              .fontSize(13)
              .fontColor(this.palette.secondaryLabel)
          }
        }
        .layoutWeight(1)
        .alignItems(HorizontalAlign.Start)

        if (item.status === 'failed') {
          Button('重试')
            .height(36)
            .fontSize(14)
            .fontColor(this.palette.action)
            .backgroundColor(this.palette.accentSoft)
            .onClick(() => this.store.startDownload(item.transfer))
        }

        Button({ type: ButtonType.Circle, stateEffect: true }) {
          SymbolGlyph($r('sys.symbol.xmark'))
            .fontSize(18)
            .fontColor([this.palette.secondaryLabel])
        }
        .width(40)
        .height(40)
        .backgroundColor(Color.Transparent)
        .accessibilityText('移除下载记录')
        .onClick(() => this.store.removeDownload(item.sessionId))
      }
      .width('100%')

      if (item.status === 'downloading') {
        Progress({ value: item.progress, total: 100, type: ProgressType.Linear })
          .width('100%')
          .color(this.palette.action)
          .backgroundColor(this.palette.bgElevated)
      } else if (item.status === 'completed') {
        Row({ space: 8 }) {
          this.FileAction('预览', () => {
            void this.handlePreview(item);
          })
          this.FileAction('另存为', () => {
            void this.handleSaveToFiles(item);
          })
          this.FileAction('分享', () => {
            void this.handleShare(item);
          })
        }
        .width('100%')
      }
    }
    .width('100%')
    .padding(16)
    .backgroundColor(this.palette.bgSurface)
    .borderRadius(18)
  }

  build() {
    Column() {
      Row({ space: 8 }) {
        Button({ type: ButtonType.Circle, stateEffect: true }) {
          SymbolGlyph($r('sys.symbol.chevron_left'))
            .fontSize(22)
            .fontColor([this.palette.textPrimary])
        }
        .width(40)
        .height(40)
        .accessibilityText('返回文件传输')
        .backgroundColor(this.palette.bgSurface)
        .onClick(() => this.onBack())

        Text('下载')
          .fontSize(24)
          .fontWeight(FontWeight.Bold)
          .fontColor(this.palette.textPrimary)
          .layoutWeight(1)

        if (this.hasCompletedDownloads()) {
          Button({ type: ButtonType.Normal, stateEffect: true }) {
            Text('清除已完成')
              .fontSize(13)
              .fontWeight(FontWeight.Medium)
              .fontColor(this.palette.action)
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
      .height(64)
      .padding({ left: 16, right: 16 })

      if (this.downloads.length === 0) {
        Column({ space: 14 }) {
          Image($r('app.media.mascot_hop'))
            .width(136)
            .height(112)
            .objectFit(ImageFit.Contain)
            .accessibilityLevel('no')
          Text('暂无下载记录')
            .fontSize(16)
            .fontColor(this.palette.secondaryLabel)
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
                  this.DownloadRow(item)
                }
              },
              (item: DownloadProgress) => `${item.sessionId}_${item.status}_${item.progress}`
            )
          }
          .width('100%')
          .height('100%')
          .padding({ left: 16, right: 16, top: 6, bottom: 16 })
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
