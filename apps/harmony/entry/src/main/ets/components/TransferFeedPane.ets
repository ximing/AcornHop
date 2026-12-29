import { common } from '@kit.AbilityKit';
import {
  TransferFilter,
  TransferSession,
  UploadProgress,
} from '../model/Types';
import { countNewTransfers, filterTransfers, formatEta, formatSize } from '../model/Formatters';
import { fileKindForName } from '../model/file-kind';
import { ThemePalette } from '../theme/ThemeTokens';
import { AppStore } from '../services/AppStore';
import {
  capturePhoto,
  pickDocuments,
  pickPhotos,
  readTextFromClipboard,
} from '../services/PlatformService';
import { TransferCard } from './TransferCard';
import { FileIcon } from './file-icon';

interface FilterOption {
  label: string;
  value: TransferFilter;
}

const FILTER_OPTIONS: FilterOption[] = [
  { label: '全部', value: 'all' },
  { label: '文件', value: 'file' },
  { label: '文本', value: 'text' },
];

@Component
export struct TransferFeedPane {
  @Prop palette: ThemePalette;
  @Prop @Watch('onTransfersChanged') transfers: TransferSession[] = [];
  @Prop @Watch('onFilterChanged') filter: TransferFilter = 'all';
  @Prop loading: boolean = false;
  @Prop refreshing: boolean = false;
  @Prop loadingOlder: boolean = false;
  @Prop hasMore: boolean = true;
  @Prop uploadProgress: UploadProgress[] = [];
  @Prop socketConnected: boolean = false;
  @Prop selectedTransferId: string = '';
  @Prop showMobileHeader: boolean = true;
  @Prop compactCards: boolean = false;
  @Prop isTabletop: boolean = false;
  @Prop tabletopTopHeight: number = 0;
  @Prop tabletopHingeGap: number = 0;
  @Link draftText: string;

  onOpenDrawer: () => void = () => {};
  onOpenDownloads: () => void = () => {};
  onSelectTransfer: (transfer: TransferSession) => void = () => {};
  onDownloadTransfer: (transfer: TransferSession) => void = () => {};

  @State atBottom: boolean = true;
  @State newTransferCount: number = 0;
  @State sendingText: boolean = false;

  private store: AppStore = AppStore.getInstance();
  private listScroller: Scroller = new Scroller();
  private lastVisibleId: string = '';
  private scrollTimer: number = -1;

  private getFilteredTransfers(): TransferSession[] {
    return filterTransfers(this.transfers, this.filter, '', 'all');
  }

  aboutToDisappear(): void {
    clearTimeout(this.scrollTimer);
  }

  private onFilterChanged(): void {
    this.atBottom = true;
    this.newTransferCount = 0;
    this.lastVisibleId = '';
    this.onTransfersChanged();
  }

  private onTransfersChanged(): void {
    const items = this.getFilteredTransfers();
    if (!items.length) {
      this.lastVisibleId = '';
      this.newTransferCount = 0;
      return;
    }
    const latest = items[items.length - 1].id;
    if (latest === this.lastVisibleId) {
      return; // Loading older records prepends rows, never jump to the end.
    }
    const previous = this.lastVisibleId;
    this.lastVisibleId = latest;
    const added = countNewTransfers(items, previous);
    if (previous && !this.atBottom) {
      this.newTransferCount += added;
      return;
    }
    clearTimeout(this.scrollTimer);
    this.scrollTimer = setTimeout(() => {
      this.scrollToBottom(added > 0);
    }, 50);
  }

  private scrollToBottom(animated: boolean = true): void {
    const count = this.getFilteredTransfers().length;
    if (count > 0) {
      // The older-history button is a ListItem too.
      this.listScroller.scrollToIndex(count - 1 + (this.hasMore ? 1 : 0), animated, ScrollAlign.END);
    }
    this.newTransferCount = 0;
    this.atBottom = true;
  }

  private async handleSelectFiles(): Promise<void> {
    const context = this.getUIContext().getHostContext() as common.UIAbilityContext;
    try {
      const files = await pickDocuments(context, 20);
      if (files.length > 0) {
        void this.store.uploadFiles(files);
      }
    } catch {
      this.store.showToast('选择文件失败');
    }
  }

  private async handlePickPhotos(): Promise<void> {
    try {
      const files = await pickPhotos(20);
      if (files.length > 0) {
        void this.store.uploadFiles(files);
      }
    } catch {
      this.store.showToast('选择图片失败');
    }
  }

  private async handleCapturePhoto(): Promise<void> {
    const context = this.getUIContext().getHostContext() as common.UIAbilityContext;
    try {
      const photo = await capturePhoto(context);
      if (photo) {
        void this.store.uploadFiles([photo]);
      }
    } catch {
      this.store.showToast('拍照失败');
    }
  }

  private async handlePasteClipboard(): Promise<void> {
    try {
      const text = await readTextFromClipboard();
      if (text && text.length > 0) {
        this.draftText = this.draftText.length > 0 ? `${this.draftText}\n${text}` : text;
      } else {
        this.store.showToast('剪贴板为空');
      }
    } catch {
      this.store.showToast('无法读取剪贴板');
    }
  }

  private async handleSendText(): Promise<void> {
    const draft = this.draftText;
    const trimmed = draft.trim();
    if (!trimmed || this.sendingText) {
      return;
    }
    this.sendingText = true;
    try {
      await this.store.sendText(trimmed);
      if (this.draftText === draft) {
        this.draftText = '';
      }
    } catch {
      this.store.showToast('发送失败');
    } finally {
      this.sendingText = false;
    }
  }

  private async handleSwipeDelete(transfer: TransferSession): Promise<void> {
    try {
      await this.store.deleteTransfer(transfer.id);
      this.store.showToast('已删除');
    } catch {
      this.store.showToast('删除失败');
    }
  }

  @Builder
  private SwipeDeleteButton(transfer: TransferSession) {
    Button({ type: ButtonType.Normal, stateEffect: true }) {
      Image($r('app.media.ic_trash'))
        .width(20)
        .height(20)
        .fillColor('#FFFFFF')
    }
    .width(74)
    .height('100%')
    .backgroundColor(this.palette.danger)
    .borderRadius({ topRight: 18, bottomRight: 18 })
    .onClick(() => {
      void this.handleSwipeDelete(transfer);
    })
  }

  @Builder
  private HeaderBar() {
    Row({ space: 10 }) {
      if (this.showMobileHeader) {
        Button({ type: ButtonType.Circle, stateEffect: true }) {
          SymbolGlyph($r('sys.symbol.line_3_horizontal'))
            .fontSize(22)
            .fontColor([this.palette.textPrimary])
        }
        .width(40)
        .height(40)
        .backgroundColor(this.palette.bgSurface)
        .accessibilityText('打开导航菜单')
        .onClick(() => this.onOpenDrawer())
      }

      Row({ space: 8 }) {
        if (this.showMobileHeader) {
          Image($r('app.media.acornhop'))
            .width(30)
            .height(30)
            .accessibilityLevel('no')
        }
        Text('文件传输')
          .fontSize(this.showMobileHeader ? 21 : 24)
          .fontWeight(FontWeight.Bold)
          .fontColor(this.palette.textPrimary)
          .maxLines(1)
          .minFontSize(17)
          .maxFontSize(this.showMobileHeader ? 21 : 24)
        Row()
          .width(8)
          .height(8)
          .borderRadius(4)
          .backgroundColor(this.socketConnected ? this.palette.success : this.palette.danger)
          .accessibilityText(this.socketConnected ? '实时同步已连接' : '等待重新连接')
      }
      .layoutWeight(1)

      Button({ type: ButtonType.Capsule, stateEffect: true }) {
        Row({ space: 5 }) {
          SymbolGlyph($r('sys.symbol.arrow_down_circle'))
            .fontSize(20)
            .fontColor([this.palette.action])
          Text('下载')
            .fontSize(15)
            .fontWeight(FontWeight.Medium)
            .fontColor(this.palette.action)
        }
      }
      .height(40)
      .padding({ left: 14, right: 14 })
      .backgroundColor(this.palette.bgSurface)
      .accessibilityText('下载管理')
      .onClick(() => this.onOpenDownloads())
    }
    .width('100%')
    .height(64)
    .padding({ left: 16, right: 16 })
  }

  @Builder
  private UploadProgressSection() {
    if (this.uploadProgress.length > 0) {
      List({ space: 8 }) {
        ForEach(
          this.uploadProgress,
          (p: UploadProgress) => {
            ListItem() {
              Row({ space: this.compactCards ? 8 : 12 }) {
                FileIcon({ kind: fileKindForName(p.fileName), iconSize: 32 })
                Column({ space: 3 }) {
                  Text(p.fileName)
                    .fontSize(14)
                    .fontWeight(FontWeight.Medium)
                    .fontColor(this.palette.textPrimary)
                    .maxLines(1)
                    .textOverflow({ overflow: TextOverflow.Ellipsis })
                  if (p.status === 'uploading') {
                    Text(
                      `${p.progress.toFixed(0)}% · ${formatSize(p.speed)}/s · 剩余 ${formatEta(p.eta)}`
                    )
                      .fontSize(12)
                      .fontColor(this.palette.secondaryLabel)
                  } else if (p.status === 'completed') {
                    Text('上传完成')
                      .fontSize(12)
                      .fontColor(this.palette.success)
                  } else if (p.status === 'failed') {
                    Text('上传失败')
                      .fontSize(12)
                      .fontColor(this.palette.danger)
                  } else {
                    Text('已取消')
                      .fontSize(12)
                      .fontColor(this.palette.textMuted)
                  }
                }
                .layoutWeight(1)
                .alignItems(HorizontalAlign.Start)

                Column({ space: 6 }) {
                  Button({ type: ButtonType.Normal, stateEffect: true }) {
                    Image($r('app.media.ic_close'))
                      .width(16)
                      .height(16)
                      .fillColor(this.palette.secondaryLabel)
                  }
                  .width(28)
                  .height(28)
                  .borderRadius(6)
                  .backgroundColor(Color.Transparent)
                  .onClick(() => {
                    if (p.status === 'uploading') {
                      void this.store.cancelUpload(p.sessionId);
                    } else {
                      this.store.removeUpload(p.sessionId);
                    }
                  })

                  if (p.status === 'uploading') {
                    Progress({ value: p.progress, total: 100, type: ProgressType.Linear })
                      .width(this.compactCards ? 44 : 64)
                      .height(4)
                      .color(this.palette.accent)
                      .backgroundColor(this.palette.bgElevated)
                  }
                }
                .alignItems(HorizontalAlign.End)
              }
              .width('100%')
              .constraintSize({ minHeight: 64 })
              .padding(12)
              .backgroundColor(this.palette.bgSurface)
              .borderRadius(16)
            }
          },
          (p: UploadProgress) => `${p.sessionId}_${p.status}_${Math.round(p.progress)}`
        )
      }
      .width('100%')
      .constraintSize({ maxHeight: this.isTabletop ? 68 : 140 })
      .padding({ left: 16, right: 16, bottom: 4 })
    }
  }

  @Builder
  private FilterTabsRow() {
    Row() {
      ForEach(
        FILTER_OPTIONS,
        (opt: FilterOption) => {
          Button({ type: ButtonType.Capsule, stateEffect: true }) {
            Text(opt.label)
              .fontSize(15)
              .fontWeight(this.filter === opt.value ? FontWeight.Medium : FontWeight.Regular)
              .fontColor(this.filter === opt.value ? this.palette.action : this.palette.secondaryLabel)
          }
          .layoutWeight(1)
          .height(36)
          .backgroundColor(this.filter === opt.value ? this.palette.bgSurface : Color.Transparent)
          .accessibilityText(this.filter === opt.value ? opt.label + '，已选中' : opt.label)
          .onClick(() => this.store.setFilter(opt.value))
        },
        (opt: FilterOption) => opt.value
      )
    }
    .padding(4)
    .borderRadius(22)
    .backgroundColor(this.palette.segmentTrack)
    .margin({ left: 16, right: 16, top: 4, bottom: 8 })
  }

  @Builder
  private SendAction(icon: Resource, label: string, action: () => void) {
    Button({ type: ButtonType.Normal, stateEffect: true }) {
      Column({ space: 4 }) {
        SymbolGlyph(icon)
          .fontSize(25)
          .fontColor([this.palette.action])
        Text(label)
          .fontSize(13)
          .fontColor(this.palette.textPrimary)
      }
    }
    .layoutWeight(1)
    .height(58)
    .borderRadius(16)
    .backgroundColor(this.palette.bgSurface)
    .onClick(action)
  }

  @Builder
  private ComposerToolbar() {
    Column({ space: 8 }) {
      Row({ space: 10 }) {
        TextArea({ text: this.draftText, placeholder: '发送文字或链接' })
          .layoutWeight(1)
          .constraintSize({ minHeight: 44, maxHeight: 108 })
          .fontSize(16)
          .fontColor(this.palette.textPrimary)
          .placeholderColor(this.palette.secondaryLabel)
          .backgroundColor(this.palette.bgElevated)
          .borderRadius(22)
          .padding({ left: 16, right: 16, top: 11, bottom: 11 })
          .onChange((val: string) => {
            this.draftText = val;
          })

        Button({ type: ButtonType.Circle, stateEffect: true }) {
          if (this.sendingText) {
            LoadingProgress()
              .width(22)
              .height(22)
              .color(this.palette.onAction)
          } else {
            SymbolGlyph($r('sys.symbol.arrow_up'))
              .fontSize(23)
              .fontWeight(FontWeight.Bold)
              .fontColor([this.palette.onAction])
          }
        }
        .width(44)
        .height(44)
        .backgroundColor(this.palette.action)
        .accessibilityText('发送文字')
        .enabled(this.draftText.trim().length > 0 && !this.sendingText)
        .onClick(() => {
          void this.handleSendText();
        })
      }
      .width('100%')
      .alignItems(VerticalAlign.Bottom)

      Row() {
        this.SendAction($r('sys.symbol.folder_fill'), '文件', () => {
          void this.handleSelectFiles();
        })
        this.SendAction($r('sys.symbol.picture_fill'), '相册', () => {
          void this.handlePickPhotos();
        })
        this.SendAction($r('sys.symbol.camera_fill'), '拍照', () => {
          void this.handleCapturePhoto();
        })
        // The entire paste target must be a native security component.
        PasteButton({ icon: PasteIconStyle.LINES, text: PasteDescription.PASTE, buttonType: ButtonType.Normal })
          .layoutDirection(SecurityComponentLayoutDirection.VERTICAL)
          .width('25%')
          .height(58)
          .borderRadius(16)
          .backgroundColor(this.palette.bgSurface)
          .iconColor(this.palette.action)
          .iconSize(23)
          .fontColor(this.palette.textPrimary)
          .fontSize(13)
          .textIconSpace(5)
          .padding(4)
          .onClick((_event: ClickEvent, result: PasteButtonOnClickResult) => {
            if (result === PasteButtonOnClickResult.SUCCESS) {
              void this.handlePasteClipboard();
            } else {
              this.store.showToast('剪贴板授权未通过');
            }
          })
      }
      .width('100%')
    }
    .padding({ left: 12, right: 12, top: 12, bottom: 8 })
    .backgroundColor(this.palette.bgSurface)
    .borderRadius(26)
    .margin({ left: 12, right: 12, bottom: 8 })
  }

  @Builder
  private FeedListArea() {
    Stack({ alignContent: Alignment.Bottom }) {
      if (this.loading && this.transfers.length === 0) {
        Column() {
          LoadingProgress()
            .width(36)
            .height(36)
            .color(this.palette.accent)
        }
        .width('100%')
        .height('100%')
        .justifyContent(FlexAlign.Center)
        .alignItems(HorizontalAlign.Center)
      } else {
        Refresh({ refreshing: this.refreshing }) {
          if (this.getFilteredTransfers().length === 0) {
            Column({ space: 12 }) {
              if (this.showMobileHeader && !this.isTabletop) {
                Image($r('app.media.mascot_hop'))
                  .width(150)
                  .height(122)
                  .objectFit(ImageFit.Contain)
                  .accessibilityLevel('no')
              }
              Text(this.filter === 'all' ? '还没有传输记录' : this.filter === 'file' ? '暂无文件' : '暂无文本')
                .fontSize(18)
                .fontWeight(FontWeight.Medium)
                .fontColor(this.palette.textPrimary)
              if (this.hasMore && this.transfers.length > 0) {
                Button('加载更早的记录')
                  .enabled(!this.loadingOlder)
                  .backgroundColor(this.palette.bgSurface)
                  .fontColor(this.palette.action)
                  .onClick(() => {
                    void this.store.loadOlderTransfers();
                  })
              } else {
                Text('从下方发送文件、照片或文字')
                  .fontSize(14)
                  .fontColor(this.palette.secondaryLabel)
              }
            }
            .width('100%')
            .height('100%')
            .justifyContent(FlexAlign.Center)
            .alignItems(HorizontalAlign.Center)
          } else {
            List({ space: 10, scroller: this.listScroller }) {
              if (this.hasMore) {
                ListItem() {
                  Row() {
                    if (this.loadingOlder) {
                      LoadingProgress()
                        .width(20)
                        .height(20)
                        .color(this.palette.secondaryLabel)
                    } else {
                      Text('加载更多历史记录')
                        .fontSize(13)
                        .fontColor(this.palette.secondaryLabel)
                    }
                  }
                  .width('100%')
                  .height(40)
                  .justifyContent(FlexAlign.Center)
                  .onClick(() => {
                    void this.store.loadOlderTransfers();
                  })
                }
              }

              ForEach(
                this.getFilteredTransfers(),
                (item: TransferSession) => {
                  ListItem() {
                    TransferCard({
                      transfer: item,
                      palette: this.palette,
                      selected: this.selectedTransferId === item.id,
                      compact: this.compactCards,
                      onSelect: (t: TransferSession) => {
                        this.onSelectTransfer(t);
                      },
                      onDownload: (t: TransferSession) => {
                        this.onDownloadTransfer(t);
                      },
                    })
                  }
                  .swipeAction({
                    end: {
                      builder: () => {
                        this.SwipeDeleteButton(item);
                      },
                    },
                  })
                },
                (item: TransferSession) => `${item.id}_${item.status}_${item.createdAt}`
              )
            }
            .width('100%')
            .height('100%')
            .padding({ left: 16, right: 16, top: 6, bottom: 12 })
            .scrollBar(BarState.Auto)
            .onScrollIndex((_start: number, end: number) => {
              const total = this.getFilteredTransfers().length + (this.hasMore ? 1 : 0);
              const nearBottom = end >= total - 2;
              this.atBottom = nearBottom;
              if (nearBottom) {
                this.newTransferCount = 0;
              }
            })
            .onAppear(() => {
              this.onFilterChanged();
            })
          }
        }
        .onRefreshing(() => {
          void this.store.refreshTransfers();
        })
        .width('100%')
        .height('100%')
      }

      // Floating new transfer banner
      if (this.newTransferCount > 0) {
        Button({ type: ButtonType.Capsule, stateEffect: true }) {
          Row({ space: 6 }) {
            Text(`${this.newTransferCount} 条新传输`)
              .fontSize(13)
              .fontWeight(FontWeight.Medium)
              .fontColor(this.palette.onAccent)
            Image($r('app.media.ic_chevron_down'))
              .width(15)
              .height(15)
              .fillColor(this.palette.onAccent)
          }
          .padding({ left: 14, right: 14, top: 8, bottom: 8 })
        }
        .backgroundColor(this.palette.accent)
        .margin({ bottom: 14 })
        .onClick(() => {
          this.scrollToBottom();
        })
      } else if (!this.atBottom && this.getFilteredTransfers().length > 4) {
        Row() {
          Blank()
          Button({ type: ButtonType.Circle, stateEffect: true }) {
            Image($r('app.media.ic_chevron_down'))
              .width(20)
              .height(20)
              .fillColor(this.palette.secondaryLabel)
          }
          .width(40)
          .height(40)
          .backgroundColor(this.palette.bgSurface)
          .border({ width: 1, color: this.palette.borderSubtle })
          .margin({ right: 16, bottom: 14 })
          .onClick(() => {
            this.scrollToBottom();
          })
        }
        .width('100%')
      }
    }
    .layoutWeight(1)
    .width('100%')
  }

  build() {
    if (this.isTabletop && this.tabletopTopHeight > 0) {
      // Half-folded horizontal crease layout: feed on top half, composer on bottom half
      Column() {
        Column() {
          this.HeaderBar()
          this.UploadProgressSection()
          this.FeedListArea()
        }
        .width('100%')
        .height(this.tabletopTopHeight)

        // Crease safe zone (kept empty)
        Row()
          .width('100%')
          .height(this.tabletopHingeGap)
          .backgroundColor(this.palette.bgPrimary)

        // Lower half interactive deck
        Column() {
          this.FilterTabsRow()
          Blank()
          this.ComposerToolbar()
        }
        .width('100%')
        .layoutWeight(1)
        .backgroundColor(this.palette.bgPrimary)
      }
      .width('100%')
      .height('100%')
      .backgroundColor(this.palette.bgPrimary)
    } else {
      Column() {
        this.HeaderBar()
        this.FilterTabsRow()
        this.UploadProgressSection()
        this.FeedListArea()
        this.ComposerToolbar()
      }
      .width('100%')
      .height('100%')
      .backgroundColor(this.palette.bgPrimary)
    }
  }
}
