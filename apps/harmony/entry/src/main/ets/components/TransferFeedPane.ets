import { common } from '@kit.AbilityKit';
import {
  TransferFilter,
  TransferSession,
  UploadProgress,
} from '../model/Types';
import { filterTransfers, formatEta, formatSize } from '../model/Formatters';
import { ThemePalette } from '../theme/ThemeTokens';
import { AppStore } from '../services/AppStore';
import {
  capturePhoto,
  pickDocuments,
  pickPhotos,
  readTextFromClipboard,
} from '../services/PlatformService';
import { TransferCard } from './TransferCard';

interface FilterOption {
  label: string;
  value: TransferFilter;
}

const FILTER_OPTIONS: FilterOption[] = [
  { label: 'ALL', value: 'all' },
  { label: 'FILES', value: 'file' },
  { label: 'TEXT', value: 'text' },
];

@Component
export struct TransferFeedPane {
  @Prop palette: ThemePalette;
  @Prop transfers: TransferSession[] = [];
  @Prop filter: TransferFilter = 'all';
  @Prop loading: boolean = false;
  @Prop refreshing: boolean = false;
  @Prop loadingOlder: boolean = false;
  @Prop hasMore: boolean = true;
  @Prop uploadProgress: UploadProgress[] = [];
  @Prop socketConnected: boolean = false;
  @Prop selectedTransferId: string = '';
  @Prop showMobileHeader: boolean = true;
  @Prop isTabletop: boolean = false;
  @Prop tabletopTopHeight: number = 0;
  @Prop tabletopHingeGap: number = 0;
  @Link draftText: string;

  onOpenDrawer: () => void = () => {};
  onOpenSearch: () => void = () => {};
  onSelectTransfer: (transfer: TransferSession) => void = () => {};
  onDownloadTransfer: (transfer: TransferSession) => void = () => {};

  @State atBottom: boolean = true;
  @State newTransferCount: number = 0;
  @State showMediaMenu: boolean = false;
  @State sendingText: boolean = false;

  private store: AppStore = AppStore.getInstance();
  private listScroller: Scroller = new Scroller();
  private prevTransferCount: number = 0;
  private hasScrolledInitially: boolean = false;

  private getFilteredTransfers(): TransferSession[] {
    return filterTransfers(this.transfers, this.filter, '', 'all');
  }

  aboutToAppear(): void {
    this.prevTransferCount = this.transfers.length;
  }

  private checkNewTransfersAndAutoScroll(filteredCount: number): void {
    if (this.transfers.length > this.prevTransferCount) {
      const delta = this.transfers.length - this.prevTransferCount;
      if (!this.atBottom && this.hasScrolledInitially) {
        this.newTransferCount += delta;
      } else if (filteredCount > 0) {
        setTimeout(() => {
          this.listScroller.scrollToIndex(filteredCount - 1, true, ScrollAlign.END);
        }, 60);
      }
    } else if (!this.hasScrolledInitially && filteredCount > 0) {
      this.hasScrolledInitially = true;
      setTimeout(() => {
        this.listScroller.scrollToIndex(filteredCount - 1, false, ScrollAlign.END);
      }, 40);
    }
    this.prevTransferCount = this.transfers.length;
  }

  private scrollToBottom(): void {
    const filtered = this.getFilteredTransfers();
    if (filtered.length > 0) {
      this.listScroller.scrollToIndex(filtered.length - 1, true, ScrollAlign.END);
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
    this.showMediaMenu = false;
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
    this.showMediaMenu = false;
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
    const trimmed = this.draftText.trim();
    if (!trimmed || this.sendingText) {
      return;
    }
    this.sendingText = true;
    try {
      await this.store.sendText(trimmed);
      this.draftText = '';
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
    .borderRadius({ topRight: 12, bottomRight: 12 })
    .onClick(() => {
      void this.handleSwipeDelete(transfer);
    })
  }

  @Builder
  private HeaderBar() {
    Row() {
      if (this.showMobileHeader) {
        Button({ type: ButtonType.Normal, stateEffect: true }) {
          Image($r('app.media.ic_menu'))
            .width(22)
            .height(22)
            .fillColor(this.palette.textPrimary)
        }
        .width(42)
        .height(42)
        .borderRadius(10)
        .backgroundColor(Color.Transparent)
        .onClick(() => {
          this.onOpenDrawer();
        })
      }

      Row({ space: 6 }) {
        Text('ZEN_SEND')
          .fontSize(16)
          .fontWeight(FontWeight.Medium)
          .fontColor(this.palette.textPrimary)
          .letterSpacing(1)
        Circle()
          .width(7)
          .height(7)
          .fill(this.socketConnected ? this.palette.success : this.palette.danger)
      }
      .layoutWeight(1)
      .justifyContent(this.showMobileHeader ? FlexAlign.Center : FlexAlign.Start)

      Row({ space: 4 }) {
        Button({ type: ButtonType.Normal, stateEffect: true }) {
          Image($r('app.media.ic_refresh'))
            .width(19)
            .height(19)
            .fillColor(this.palette.textSecondary)
        }
        .width(38)
        .height(38)
        .borderRadius(10)
        .backgroundColor(Color.Transparent)
        .onClick(() => {
          void this.store.refreshTransfers();
        })

        Button({ type: ButtonType.Normal, stateEffect: true }) {
          Image($r('app.media.ic_search'))
            .width(20)
            .height(20)
            .fillColor(this.palette.textPrimary)
        }
        .width(38)
        .height(38)
        .borderRadius(10)
        .backgroundColor(Color.Transparent)
        .onClick(() => {
          this.onOpenSearch();
        })
      }
    }
    .width('100%')
    .height(54)
    .padding({ left: 12, right: 12 })
    .backgroundColor(this.palette.bgSurface)
    .border({ width: { bottom: 1 }, color: this.palette.borderSubtle })
  }

  @Builder
  private UploadProgressSection() {
    if (this.uploadProgress.length > 0) {
      Column({ space: 8 }) {
        ForEach(
          this.uploadProgress,
          (p: UploadProgress) => {
            Row({ space: 12 }) {
              Column({ space: 3 }) {
                Text(p.fileName)
                  .fontSize(14)
                  .fontWeight(FontWeight.Medium)
                  .fontColor(this.palette.textPrimary)
                  .maxLines(1)
                  .textOverflow({ overflow: TextOverflow.Ellipsis })
                if (p.status === 'uploading') {
                  Text(
                    `${p.progress.toFixed(0)}% · ${formatSize(p.speed)}/s · ETA ${formatEta(p.eta)}`
                  )
                    .fontSize(12)
                    .fontColor(this.palette.textSecondary)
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
                    .fillColor(this.palette.textSecondary)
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
                    .width(64)
                    .height(4)
                    .color(this.palette.accent)
                    .backgroundColor(this.palette.bgElevated)
                }
              }
              .alignItems(HorizontalAlign.End)
            }
            .width('100%')
            .padding(12)
            .backgroundColor(this.palette.bgSurface)
            .borderRadius(10)
          },
          (p: UploadProgress) => `${p.sessionId}_${p.status}_${Math.round(p.progress)}`
        )
      }
      .width('100%')
      .padding({ left: 16, right: 16, top: 8, bottom: 4 })
    }
  }

  @Builder
  private FilterTabsRow() {
    Row({ space: 8 }) {
      ForEach(
        FILTER_OPTIONS,
        (opt: FilterOption) => {
          Button({ type: ButtonType.Normal, stateEffect: true }) {
            Text(opt.label)
              .fontSize(12)
              .fontWeight(FontWeight.Medium)
              .fontColor(
                this.filter === opt.value ? this.palette.accent : this.palette.textSecondary
              )
          }
          .height(34)
          .padding({ left: 16, right: 16 })
          .borderRadius(8)
          .backgroundColor(
            this.filter === opt.value ? this.palette.accentSoft : this.palette.bgElevated
          )
          .onClick(() => {
            this.store.setFilter(opt.value);
          })
        },
        (opt: FilterOption) => opt.value
      )
    }
    .width('100%')
    .padding({ left: 16, right: 16, top: 10, bottom: 10 })
  }

  @Builder
  private MediaPickerSheet() {
    if (this.showMediaMenu) {
      Row({ space: 10 }) {
        Button({ type: ButtonType.Normal, stateEffect: true }) {
          Row({ space: 6 }) {
            Image($r('app.media.ic_image'))
              .width(16)
              .height(16)
              .fillColor(this.palette.textPrimary)
            Text('从相册选择')
              .fontSize(13)
              .fontColor(this.palette.textPrimary)
          }
        }
        .height(36)
        .padding({ left: 12, right: 12 })
        .backgroundColor(this.palette.bgElevated)
        .borderRadius(8)
        .onClick(() => {
          void this.handlePickPhotos();
        })

        Button({ type: ButtonType.Normal, stateEffect: true }) {
          Row({ space: 6 }) {
            Image($r('app.media.ic_camera'))
              .width(16)
              .height(16)
              .fillColor(this.palette.textPrimary)
            Text('拍摄照片')
              .fontSize(13)
              .fontColor(this.palette.textPrimary)
          }
        }
        .height(36)
        .padding({ left: 12, right: 12 })
        .backgroundColor(this.palette.bgElevated)
        .borderRadius(8)
        .onClick(() => {
          void this.handleCapturePhoto();
        })

        Blank()

        Button({ type: ButtonType.Normal, stateEffect: true }) {
          Image($r('app.media.ic_close'))
            .width(16)
            .height(16)
            .fillColor(this.palette.textSecondary)
        }
        .width(32)
        .height(32)
        .borderRadius(8)
        .backgroundColor(Color.Transparent)
        .onClick(() => {
          this.showMediaMenu = false;
        })
      }
      .width('100%')
      .padding({ left: 12, right: 12, top: 8, bottom: 4 })
      .backgroundColor(this.palette.bgSurface)
    }
  }

  @Builder
  private ComposerToolbar() {
    Column({ space: 6 }) {
      this.MediaPickerSheet()

      Row({ space: 8 }) {
        Button({ type: ButtonType.Normal, stateEffect: true }) {
          Image($r('app.media.ic_folder'))
            .width(19)
            .height(19)
            .fillColor(this.palette.textPrimary)
        }
        .width(36)
        .height(36)
        .borderRadius(9)
        .backgroundColor(this.palette.bgElevated)
        .onClick(() => {
          void this.handleSelectFiles();
        })

        Button({ type: ButtonType.Normal, stateEffect: true }) {
          Image($r('app.media.ic_image'))
            .width(19)
            .height(19)
            .fillColor(this.showMediaMenu ? this.palette.accent : this.palette.textPrimary)
        }
        .width(36)
        .height(36)
        .borderRadius(9)
        .backgroundColor(this.showMediaMenu ? this.palette.accentSoft : this.palette.bgElevated)
        .onClick(() => {
          this.showMediaMenu = !this.showMediaMenu;
        })

        // Native HarmonyOS PasteButton with explicit solid surface background to satisfy SecurityComponent contrast rules
        PasteButton({ icon: PasteIconStyle.LINES, buttonType: ButtonType.Normal })
          .width(36)
          .height(36)
          .borderRadius(9)
          .backgroundColor(this.palette.bgElevated)
          .iconColor(this.palette.textPrimary)
          .iconSize(18)
          .padding(8)
          .onClick((_event: ClickEvent, result: PasteButtonOnClickResult) => {
            if (result === PasteButtonOnClickResult.SUCCESS) {
              void this.handlePasteClipboard();
            } else {
              this.store.showToast('剪贴板授权未通过');
            }
          })
      }
      .width('100%')

      Row({ space: 8 }) {
        TextArea({ text: this.draftText, placeholder: '输入文字...' })
          .layoutWeight(1)
          .constraintSize({ minHeight: 40, maxHeight: 110 })
          .fontSize(14)
          .fontColor(this.palette.textPrimary)
          .placeholderColor(this.palette.textMuted)
          .backgroundColor(this.palette.bgElevated)
          .borderRadius(20)
          .padding({ left: 16, right: 16, top: 10, bottom: 10 })
          .onChange((val: string) => {
            this.draftText = val;
          })

        Button({ type: ButtonType.Circle, stateEffect: true }) {
          Image($r('app.media.ic_send'))
            .width(18)
            .height(18)
            .fillColor(
              this.draftText.trim().length > 0 ? this.palette.bgPrimary : this.palette.textMuted
            )
        }
        .width(40)
        .height(40)
        .backgroundColor(
          this.draftText.trim().length > 0 ? this.palette.textPrimary : this.palette.bgElevated
        )
        .enabled(this.draftText.trim().length > 0 && !this.sendingText)
        .onClick(() => {
          void this.handleSendText();
        })
      }
      .width('100%')
      .alignItems(VerticalAlign.Bottom)
    }
    .width('100%')
    .padding({ left: 12, right: 12, top: 6, bottom: 10 })
    .backgroundColor(this.palette.bgSurface)
    .border({ width: { top: 1 }, color: this.palette.borderSubtle })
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
              Image($r('app.media.ic_transfer'))
                .width(44)
                .height(44)
                .fillColor(this.palette.textMuted)
              Text('暂无传输记录')
                .fontSize(14)
                .fontColor(this.palette.textSecondary)
            }
            .width('100%')
            .height('100%')
            .justifyContent(FlexAlign.Center)
            .alignItems(HorizontalAlign.Center)
          } else {
            List({ space: 8, scroller: this.listScroller }) {
              if (this.hasMore) {
                ListItem() {
                  Row() {
                    if (this.loadingOlder) {
                      LoadingProgress()
                        .width(20)
                        .height(20)
                        .color(this.palette.textSecondary)
                    } else {
                      Text('加载更多历史记录')
                        .fontSize(13)
                        .fontColor(this.palette.textSecondary)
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
              const total = this.getFilteredTransfers().length;
              const nearBottom = total === 0 || end >= total - 2;
              this.atBottom = nearBottom;
              if (nearBottom) {
                this.newTransferCount = 0;
              }
            })
            .onAppear(() => {
              this.checkNewTransfersAndAutoScroll(this.getFilteredTransfers().length);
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
              .fillColor(this.palette.textSecondary)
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
        .backgroundColor(this.palette.bgSurface)
      }
      .width('100%')
      .height('100%')
      .backgroundColor(this.palette.bgPrimary)
    } else {
      Column() {
        this.HeaderBar()
        this.UploadProgressSection()
        this.FilterTabsRow()
        this.FeedListArea()
        this.ComposerToolbar()
      }
      .width('100%')
      .height('100%')
      .backgroundColor(this.palette.bgPrimary)
    }
  }
}
