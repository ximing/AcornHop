import { common } from '@kit.AbilityKit';
import {
  AppSection,
  AuthUser,
  DeviceInfo,
  DownloadProgress,
  IncomingSharePayload,
  NoteListItem,
  NoteSearchHit,
  ThemePreference,
  TransferFilter,
  TransferSession,
  UploadProgress,
} from '../model/Types';
import { AdaptiveLayoutMetrics, computeAdaptiveLayout } from '../model/Viewport';
import { resolvePalette, resolveThemeMode, ThemePalette } from '../theme/ThemeTokens';
import { AppStore } from '../services/AppStore';
import { LoginView } from '../components/LoginView';
import { NavigationShell } from '../components/NavigationShell';
import { TransferFeedPane } from '../components/TransferFeedPane';
import { TransferDetailPane } from '../components/TransferDetailPane';
import { NotesWorkspace } from '../components/NotesWorkspace';
import { DownloadsView } from '../components/DownloadsView';
import { SearchTransfersView } from '../components/SearchTransfersView';
import { SettingsView } from '../components/SettingsView';

@Entry
@Component
struct Index {
  // Viewport & fold metrics updated continuously by EntryAbility + page onAreaChange
  @StorageProp('systemDark') systemDark: boolean = false;
  @StorageProp('insetLeft') insetLeft: number = 0;
  @StorageProp('insetRight') insetRight: number = 0;
  @StorageProp('insetTop') insetTop: number = 0;
  @StorageProp('insetBottom') insetBottom: number = 0;
  @StorageProp('windowWidthVp') windowWidthVp: number = 390;
  @StorageProp('windowHeightVp') windowHeightVp: number = 844;
  @StorageProp('hingeX') hingeX: number = 0;
  @StorageProp('hingeY') hingeY: number = 0;
  @StorageProp('hingeWidth') hingeWidth: number = 0;
  @StorageProp('hingeHeight') hingeHeight: number = 0;
  @StorageProp('isHalfFolded') isHalfFolded: boolean = false;
  @State measuredWidthVp: number = 0;
  @State measuredHeightVp: number = 0;

  // Store-synced reactive state
  @State isReady: boolean = false;
  @State isAuthenticated: boolean = false;
  @State accessToken: string = '';
  @State user: AuthUser | null = null;
  @State serverUrl: string = '';
  @State themePreference: ThemePreference = 'system';
  @State socketConnected: boolean = false;
  @State devices: DeviceInfo[] = [];

  @State transfers: TransferSession[] = [];
  @State filter: TransferFilter = 'all';
  @State loadingTransfers: boolean = false;
  @State refreshingTransfers: boolean = false;
  @State loadingOlderTransfers: boolean = false;
  @State hasMoreTransfers: boolean = true;
  @State uploadProgress: UploadProgress[] = [];
  @State downloads: DownloadProgress[] = [];

  @State notes: NoteListItem[] = [];
  @State loadingNotes: boolean = false;
  @State noteSearchQuery: string = '';
  @State noteSearchHits: NoteSearchHit[] = [];
  @State noteSearchError: string | null = null;
  @State noteSearching: boolean = false;

  @State toastMessage: string = '';
  @State toastVisible: boolean = false;
  @State pendingShare: IncomingSharePayload | null = null;

  // Persistent UI navigation state (preserved across fold/unfold/rotation/resize!)
  @State activeSection: AppSection = 'transfers';
  @State drawerOpen: boolean = false;
  @State selectedTransfer: TransferSession | null = null;
  @State modalPreviewOpen: boolean = false;
  @State qrModalUrl: string = '';
  @State draftText: string = '';
  @State transferSearchQuery: string = '';
  @State activeNoteId: string = '';

  private store: AppStore = AppStore.getInstance();
  private unsubscribe: (() => void) | null = null;

  aboutToAppear(): void {
    const context = this.getUIContext().getHostContext() as common.UIAbilityContext;
    this.syncFromStore();
    this.unsubscribe = this.store.subscribe(() => {
      this.syncFromStore();
    });
    void this.store.init(context);
  }

  aboutToDisappear(): void {
    if (this.unsubscribe) {
      this.unsubscribe();
      this.unsubscribe = null;
    }
  }

  onBackPress(): boolean {
    if (this.qrModalUrl.length > 0) {
      this.qrModalUrl = '';
      return true;
    }
    if (this.modalPreviewOpen) {
      this.modalPreviewOpen = false;
      return true;
    }
    if (this.drawerOpen) {
      this.drawerOpen = false;
      return true;
    }
    const layout = this.getLayout();
    if (!layout.showSplitDetail && this.activeSection === 'notes' && this.activeNoteId.length > 0) {
      this.activeNoteId = '';
      void this.store.loadNotes();
      return true;
    }
    if (!layout.showSplitDetail && this.activeSection !== 'transfers') {
      this.activeSection = 'transfers';
      return true;
    }
    return false;
  }

  private syncFromStore(): void {
    this.isReady = this.store.isReady;
    this.isAuthenticated = this.store.isAuthenticated;
    this.accessToken = this.store.accessToken || '';
    this.user = this.store.user;
    this.serverUrl = this.store.serverUrl;
    this.themePreference = this.store.themePreference;
    this.socketConnected = this.store.socketConnected;
    this.devices = this.store.devices;

    this.transfers = this.store.transfers;
    this.filter = this.store.filter;
    this.loadingTransfers = this.store.loadingTransfers;
    this.refreshingTransfers = this.store.refreshingTransfers;
    this.loadingOlderTransfers = this.store.loadingOlderTransfers;
    this.hasMoreTransfers = this.store.hasMoreTransfers;
    this.uploadProgress = this.store.uploadProgress;
    this.downloads = this.store.downloads;

    this.notes = this.store.notes;
    this.loadingNotes = this.store.loadingNotes;
    this.noteSearchQuery = this.store.noteSearchQuery;
    this.noteSearchHits = this.store.noteSearchHits;
    this.noteSearchError = this.store.noteSearchError;
    this.noteSearching = this.store.isNoteSearching;

    this.toastMessage = this.store.toastMessage;
    this.toastVisible = this.store.toastVisible;
    this.pendingShare = this.store.pendingShare;

    // Keep selectedTransfer fresh or clear if deleted
    if (this.selectedTransfer) {
      let found: TransferSession | null = null;
      for (let i = 0; i < this.transfers.length; i++) {
        if (this.transfers[i].id === this.selectedTransfer.id) {
          found = this.transfers[i];
          break;
        }
      }
      this.selectedTransfer = found;
      if (!found) {
        this.modalPreviewOpen = false;
      }
    }
  }

  private getPalette(): ThemePalette {
    return resolvePalette(this.themePreference, this.systemDark);
  }

  private isDarkMode(): boolean {
    return resolveThemeMode(this.themePreference, this.systemDark) === 'dark';
  }

  private getEffectiveWidthVp(): number {
    return this.measuredWidthVp > 0 ? this.measuredWidthVp : this.windowWidthVp;
  }

  private getEffectiveHeightVp(): number {
    return this.measuredHeightVp > 0 ? this.measuredHeightVp : this.windowHeightVp;
  }

  private getLayout(): AdaptiveLayoutMetrics {
    return computeAdaptiveLayout(
      this.getEffectiveWidthVp(),
      this.getEffectiveHeightVp(),
      this.hingeX,
      this.hingeY,
      this.hingeWidth,
      this.hingeHeight,
      this.isHalfFolded
    );
  }

  private handleSelectTransfer(transfer: TransferSession): void {
    this.selectedTransfer = transfer;
    const layout = this.getLayout();
    if (!layout.showSplitDetail) {
      this.modalPreviewOpen = true;
    }
  }

  private handleDownloadTransfer(transfer: TransferSession): void {
    this.store.startDownload(transfer);
    this.modalPreviewOpen = false;
    this.activeSection = 'downloads';
  }

  private async handleDeleteTransfer(transfer: TransferSession): Promise<void> {
    try {
      await this.store.deleteTransfer(transfer.id);
      if (this.selectedTransfer?.id === transfer.id) {
        this.selectedTransfer = null;
      }
      this.modalPreviewOpen = false;
      this.store.showToast('已删除');
    } catch {
      this.store.showToast('删除失败');
    }
  }

  private async handleConfirmIncomingShare(): Promise<void> {
    const share = this.pendingShare;
    if (!share) {
      return;
    }
    this.store.setPendingShare(null);
    this.activeSection = 'transfers';
    try {
      if (share.text && share.text.trim().length > 0) {
        await this.store.sendText(share.text.trim());
      }
      if (share.files.length > 0) {
        void this.store.uploadFiles(share.files);
      }
      this.store.showToast('已开始发送分享内容');
    } catch {
      this.store.showToast('发送分享内容失败');
    }
  }

  @Builder
  private MainContentBody() {
    if (this.activeSection === 'notes') {
      NotesWorkspace({
        palette: this.getPalette(),
        notes: this.notes,
        loadingNotes: this.loadingNotes,
        searchQuery: this.noteSearchQuery,
        searchHits: this.noteSearchHits,
        searchError: this.noteSearchError,
        searching: this.noteSearching,
        serverUrl: this.serverUrl,
        accessToken: this.accessToken,
        user: this.user,
        showSplit: this.getLayout().showSplitDetail,
        listPaneWidth: this.getLayout().primaryWidth,
        hingeGap: this.getLayout().hingeGap,
        showBackButton: !this.getLayout().showSidebar && !this.getLayout().showRail,
        activeNoteId: $activeNoteId,
        onBack: () => {
          this.activeSection = 'transfers';
        },
      })
    } else if (this.activeSection === 'downloads') {
      DownloadsView({
        palette: this.getPalette(),
        downloads: this.downloads,
        showBackButton: !this.getLayout().showSidebar && !this.getLayout().showRail,
        constrainWidth: this.getLayout().showSplitDetail,
        onBack: () => {
          this.activeSection = 'transfers';
        },
      })
    } else if (this.activeSection === 'settings') {
      SettingsView({
        palette: this.getPalette(),
        user: this.user,
        serverUrl: this.serverUrl,
        themePreference: this.themePreference,
        socketConnected: this.socketConnected,
        devices: this.devices,
        showBackButton: !this.getLayout().showSidebar && !this.getLayout().showRail,
        constrainWidth: this.getLayout().showSplitDetail,
        onBack: () => {
          this.activeSection = 'transfers';
        },
      })
    } else if (this.activeSection === 'search') {
      if (this.getLayout().showSplitDetail) {
        Row() {
          Column() {
            SearchTransfersView({
              palette: this.getPalette(),
              transfers: this.transfers,
              selectedTransferId: this.selectedTransfer?.id || '',
              showBackButton: false,
              searchQuery: $transferSearchQuery,
              onSelectTransfer: (t: TransferSession) => {
                this.handleSelectTransfer(t);
              },
              onDownloadTransfer: (t: TransferSession) => {
                this.handleDownloadTransfer(t);
              },
            })
          }
          .width(this.getLayout().primaryWidth)
          .height('100%')

          Row()
            .width(this.getLayout().hingeGap)
            .height('100%')
            .backgroundColor(
              this.getLayout().hingeGap > 4
                ? this.getPalette().bgPrimary
                : this.getPalette().borderSubtle
            )

          Column() {
            TransferDetailPane({
              transfer: this.selectedTransfer,
              palette: this.getPalette(),
              isModal: false,
              socketConnected: this.socketConnected,
              serverUrl: this.serverUrl,
              onDownload: (t: TransferSession) => {
                this.handleDownloadTransfer(t);
              },
              onDelete: (t: TransferSession) => {
                void this.handleDeleteTransfer(t);
              },
              onShowQr: (url: string) => {
                this.qrModalUrl = url;
              },
            })
          }
          .layoutWeight(1)
          .height('100%')
        }
        .width('100%')
        .height('100%')
      } else {
        SearchTransfersView({
          palette: this.getPalette(),
          transfers: this.transfers,
          selectedTransferId: this.selectedTransfer?.id || '',
          showBackButton: true,
          searchQuery: $transferSearchQuery,
          onBack: () => {
            this.transferSearchQuery = '';
            this.activeSection = 'transfers';
          },
          onSelectTransfer: (t: TransferSession) => {
            this.handleSelectTransfer(t);
          },
          onDownloadTransfer: (t: TransferSession) => {
            this.handleDownloadTransfer(t);
          },
        })
      }
    } else {
      // Transfers section
      if (this.getLayout().showSplitDetail) {
        Row() {
          Column() {
            TransferFeedPane({
              palette: this.getPalette(),
              transfers: this.transfers,
              filter: this.filter,
              loading: this.loadingTransfers,
              refreshing: this.refreshingTransfers,
              loadingOlder: this.loadingOlderTransfers,
              hasMore: this.hasMoreTransfers,
              uploadProgress: this.uploadProgress,
              socketConnected: this.socketConnected,
              selectedTransferId: this.selectedTransfer?.id || '',
              showMobileHeader: false,
              isTabletop: false,
              tabletopTopHeight: 0,
              tabletopHingeGap: 0,
              draftText: $draftText,
              onOpenDrawer: () => {
                this.drawerOpen = true;
              },
              onOpenSearch: () => {
                this.activeSection = 'search';
              },
              onSelectTransfer: (t: TransferSession) => {
                this.handleSelectTransfer(t);
              },
              onDownloadTransfer: (t: TransferSession) => {
                this.handleDownloadTransfer(t);
              },
            })
          }
          .width(this.getLayout().primaryWidth)
          .height('100%')

          Row()
            .width(this.getLayout().hingeGap)
            .height('100%')
            .backgroundColor(
              this.getLayout().hingeGap > 4
                ? this.getPalette().bgPrimary
                : this.getPalette().borderSubtle
            )

          Column() {
            TransferDetailPane({
              transfer: this.selectedTransfer,
              palette: this.getPalette(),
              isModal: false,
              socketConnected: this.socketConnected,
              serverUrl: this.serverUrl,
              onDownload: (t: TransferSession) => {
                this.handleDownloadTransfer(t);
              },
              onDelete: (t: TransferSession) => {
                void this.handleDeleteTransfer(t);
              },
              onShowQr: (url: string) => {
                this.qrModalUrl = url;
              },
            })
          }
          .layoutWeight(1)
          .height('100%')
        }
        .width('100%')
        .height('100%')
      } else {
        TransferFeedPane({
          palette: this.getPalette(),
          transfers: this.transfers,
          filter: this.filter,
          loading: this.loadingTransfers,
          refreshing: this.refreshingTransfers,
          loadingOlder: this.loadingOlderTransfers,
          hasMore: this.hasMoreTransfers,
          uploadProgress: this.uploadProgress,
          socketConnected: this.socketConnected,
          selectedTransferId: '',
          showMobileHeader: true,
          isTabletop: this.getLayout().posture === 'tabletop',
          tabletopTopHeight: this.getLayout().topPaneHeight,
          tabletopHingeGap: this.getLayout().horizontalHingeGap,
          draftText: $draftText,
          onOpenDrawer: () => {
            this.drawerOpen = true;
          },
          onOpenSearch: () => {
            this.activeSection = 'search';
          },
          onSelectTransfer: (t: TransferSession) => {
            this.handleSelectTransfer(t);
          },
          onDownloadTransfer: (t: TransferSession) => {
            this.handleDownloadTransfer(t);
          },
        })
      }
    }
  }

  build() {
    Stack({ alignContent: Alignment.Center }) {
      if (!this.isReady) {
        Column() {
          LoadingProgress()
            .width(36)
            .height(36)
            .color(this.getPalette().accent)
        }
        .width('100%')
        .height('100%')
        .justifyContent(FlexAlign.Center)
        .alignItems(HorizontalAlign.Center)
        .backgroundColor(this.getPalette().bgPrimary)
      } else if (!this.isAuthenticated) {
        LoginView({
          palette: this.getPalette(),
          windowWidthVp: this.getEffectiveWidthVp(),
          insetTop: this.insetTop,
          insetBottom: this.insetBottom,
          initialServerUrl: this.serverUrl,
        })
      } else {
        // Main Authenticated Adaptive Shell
        Row() {
          if (this.getLayout().showSidebar || this.getLayout().showRail) {
            NavigationShell({
              palette: this.getPalette(),
              isDark: this.isDarkMode(),
              user: this.user,
              activeSection: this.activeSection,
              socketConnected: this.socketConnected,
              mode: this.getLayout().showSidebar ? 'sidebar' : 'rail',
              panelWidth: this.getLayout().sidebarWidth,
              insetTop: 0,
              insetBottom: 0,
              onSelectSection: (section: AppSection) => {
                this.activeSection = section;
                if (section === 'notes') {
                  void this.store.loadNotes();
                }
              },
            })
          }

          Column() {
            this.MainContentBody()
          }
          .layoutWeight(1)
          .height('100%')
        }
        .width('100%')
        .height('100%')
        .padding({
          top: this.insetTop,
          bottom: this.insetBottom,
          left: this.insetLeft,
          right: this.insetRight,
        })
        .backgroundColor(this.getPalette().bgPrimary)
      }

      // Phone slide-over Drawer overlay
      if (this.isAuthenticated && this.drawerOpen && !this.getLayout().showSidebar && !this.getLayout().showRail) {
        Stack({ alignContent: Alignment.Start }) {
          Column()
            .width('100%')
            .height('100%')
            .backgroundColor(this.getPalette().overlay)
            .onClick(() => {
              this.drawerOpen = false;
            })

          NavigationShell({
            palette: this.getPalette(),
            isDark: this.isDarkMode(),
            user: this.user,
            activeSection: this.activeSection,
            socketConnected: this.socketConnected,
            mode: 'drawer',
            panelWidth: 280,
            insetTop: this.insetTop,
            insetBottom: this.insetBottom,
            onSelectSection: (section: AppSection) => {
              this.activeSection = section;
              if (section === 'notes') {
                void this.store.loadNotes();
              }
            },
            onCloseDrawer: () => {
              this.drawerOpen = false;
            },
          })
        }
        .width('100%')
        .height('100%')
      }

      // Phone bottom-sheet Preview Modal
      if (this.isAuthenticated && this.modalPreviewOpen && !this.getLayout().showSplitDetail && this.selectedTransfer) {
        Stack({ alignContent: Alignment.Bottom }) {
          Column()
            .width('100%')
            .height('100%')
            .backgroundColor(this.getPalette().overlay)
            .onClick(() => {
              this.modalPreviewOpen = false;
            })

          Column() {
            TransferDetailPane({
              transfer: this.selectedTransfer,
              palette: this.getPalette(),
              isModal: true,
              socketConnected: this.socketConnected,
              serverUrl: this.serverUrl,
              onClose: () => {
                this.modalPreviewOpen = false;
              },
              onDownload: (t: TransferSession) => {
                this.handleDownloadTransfer(t);
              },
              onDelete: (t: TransferSession) => {
                void this.handleDeleteTransfer(t);
              },
              onShowQr: (url: string) => {
                this.qrModalUrl = url;
              },
            })
          }
          .width('100%')
          .padding({ bottom: this.insetBottom })
          .backgroundColor(this.getPalette().bgSurface)
          .borderRadius({ topLeft: 20, topRight: 20 })
        }
        .width('100%')
        .height('100%')
      }

      // Download QR Code Modal
      if (this.qrModalUrl.length > 0) {
        Stack({ alignContent: Alignment.Center }) {
          Column()
            .width('100%')
            .height('100%')
            .backgroundColor(this.getPalette().overlay)
            .onClick(() => {
              this.qrModalUrl = '';
            })

          Column({ space: 16 }) {
            Text('扫码下载')
              .fontSize(16)
              .fontWeight(FontWeight.Medium)
              .fontColor(this.getPalette().textPrimary)

            Column() {
              QRCode(this.qrModalUrl)
                .width(200)
                .height(200)
                .color('#000000')
                .backgroundColor('#FFFFFF')
            }
            .padding(16)
            .backgroundColor('#FFFFFF')
            .borderRadius(12)

            Button({ type: ButtonType.Normal, stateEffect: true }) {
              Text('关闭')
                .fontSize(14)
                .fontWeight(FontWeight.Medium)
                .fontColor(this.getPalette().textPrimary)
            }
            .height(40)
            .padding({ left: 28, right: 28 })
            .borderRadius(8)
            .backgroundColor(this.getPalette().bgElevated)
            .onClick(() => {
              this.qrModalUrl = '';
            })
          }
          .padding(24)
          .backgroundColor(this.getPalette().bgSurface)
          .borderRadius(16)
          .alignItems(HorizontalAlign.Center)
        }
        .width('100%')
        .height('100%')
      }

      // Incoming System Share Confirmation Dialog
      if (this.isAuthenticated && this.pendingShare !== null) {
        Stack({ alignContent: Alignment.Center }) {
          Column()
            .width('100%')
            .height('100%')
            .backgroundColor(this.getPalette().overlay)
            .onClick(() => {
              this.store.setPendingShare(null);
            })

          Column({ space: 14 }) {
            Text('发送到 Zen Send')
              .fontSize(16)
              .fontWeight(FontWeight.Medium)
              .fontColor(this.getPalette().textPrimary)

            if (this.pendingShare.text) {
              Text(this.pendingShare.text)
                .fontSize(14)
                .fontColor(this.getPalette().textSecondary)
                .maxLines(4)
                .textOverflow({ overflow: TextOverflow.Ellipsis })
                .width('100%')
            }

            if (this.pendingShare.files.length > 0) {
              Text(`包含 ${this.pendingShare.files.length} 个文件`)
                .fontSize(13)
                .fontColor(this.getPalette().textSecondary)
                .width('100%')
            }

            Row({ space: 10 }) {
              Button({ type: ButtonType.Normal, stateEffect: true }) {
                Text('取消')
                  .fontSize(14)
                  .fontColor(this.getPalette().textSecondary)
              }
              .layoutWeight(1)
              .height(40)
              .borderRadius(8)
              .backgroundColor(this.getPalette().bgElevated)
              .onClick(() => {
                this.store.setPendingShare(null);
              })

              Button({ type: ButtonType.Normal, stateEffect: true }) {
                Text('立即发送')
                  .fontSize(14)
                  .fontWeight(FontWeight.Medium)
                  .fontColor(this.getPalette().onAccent)
              }
              .layoutWeight(1)
              .height(40)
              .borderRadius(8)
              .backgroundColor(this.getPalette().accent)
              .onClick(() => {
                void this.handleConfirmIncomingShare();
              })
            }
            .width('100%')
          }
          .width(300)
          .padding(20)
          .backgroundColor(this.getPalette().bgSurface)
          .borderRadius(14)
          .alignItems(HorizontalAlign.Start)
        }
        .width('100%')
        .height('100%')
      }

      // Global Toast Overlay (renders above all sheets and modals)
      if (this.toastVisible && this.toastMessage.length > 0) {
        Column() {
          Blank()
          Row() {
            Text(this.toastMessage)
              .fontSize(14)
              .fontWeight(FontWeight.Medium)
              .fontColor(this.getPalette().bgPrimary)
          }
          .padding({ left: 18, right: 18, top: 11, bottom: 11 })
          .backgroundColor(this.getPalette().textPrimary)
          .borderRadius(10)
          .margin({ bottom: this.insetBottom + 84, left: 24, right: 24 })
        }
        .width('100%')
        .height('100%')
        .hitTestBehavior(HitTestMode.None)
      }
    }
    .width('100%')
    .height('100%')
    .backgroundColor(this.getPalette().bgPrimary)
    .onAreaChange((_oldVal: Area, newVal: Area) => {
      const w = Number(newVal.width);
      const h = Number(newVal.height);
      if (w > 0 && Math.abs(w - this.measuredWidthVp) >= 1) {
        this.measuredWidthVp = w;
      }
      if (h > 0 && Math.abs(h - this.measuredHeightVp) >= 1) {
        this.measuredHeightVp = h;
      }
    })
  }
}
