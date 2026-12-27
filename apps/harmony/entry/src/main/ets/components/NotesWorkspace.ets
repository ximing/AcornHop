import { webview } from '@kit.ArkWeb';
import { AuthUser, NoteListItem, NoteSearchHit } from '../model/Types';
import { buildNoteEmbedUrl, formatNoteRelativeTime } from '../model/Formatters';
import { ThemePalette } from '../theme/ThemeTokens';
import { AppStore } from '../services/AppStore';

@Component
export struct NotesWorkspace {
  @Prop palette: ThemePalette;
  @Prop notes: NoteListItem[] = [];
  @Prop loadingNotes: boolean = false;
  @Prop searchQuery: string = '';
  @Prop searchHits: NoteSearchHit[] = [];
  @Prop searchError: string | null = null;
  @Prop searching: boolean = false;
  @Prop serverUrl: string = '';
  @Prop @Watch('onAuthTokenChanged') accessToken: string = '';
  @Prop user: AuthUser | null = null;
  @Prop showSplit: boolean = false;
  @Prop listPaneWidth: number = 320;
  @Prop hingeGap: number = 1;
  @Prop showBackButton: boolean = false;

  @Link activeNoteId: string;
  @State activeQuery: string = '';
  @State activeMatchStart: number = -1;
  @State activeMatchEnd: number = -1;
  @State webLoading: boolean = false;
  @State loadedEmbedUrl: string = '';

  onBack: () => void = () => {};

  private store: AppStore = AppStore.getInstance();
  private webController: webview.WebviewController = new webview.WebviewController();
  private webAttached: boolean = false;

  aboutToAppear(): void {
    void this.store.loadNotes();
  }

  private onAuthTokenChanged(): void {
    if (this.activeNoteId.length > 0 && this.webAttached) {
      const nextUrl = this.computeEmbedUrl();
      if (nextUrl && nextUrl !== this.loadedEmbedUrl) {
        this.loadedEmbedUrl = nextUrl;
        try {
          this.webController.loadUrl(nextUrl);
        } catch {
          // ignore if controller not ready
        }
      }
    }
  }

  private computeEmbedUrl(): string {
    if (!this.activeNoteId || !this.serverUrl) {
      return '';
    }
    const displayName = this.user?.nickname || this.user?.email || 'HarmonyOS User';
    return buildNoteEmbedUrl(
      this.serverUrl,
      this.activeNoteId,
      this.accessToken,
      this.user?.id || '',
      displayName,
      this.activeQuery.length > 0 ? this.activeQuery : undefined,
      this.activeMatchStart >= 0 ? this.activeMatchStart : undefined,
      this.activeMatchEnd >= 0 ? this.activeMatchEnd : undefined
    );
  }

  private openNote(noteId: string, query: string = '', start: number = -1, end: number = -1): void {
    this.activeNoteId = noteId;
    this.activeQuery = query;
    this.activeMatchStart = start;
    this.activeMatchEnd = end;
    const nextUrl = this.computeEmbedUrl();
    if (nextUrl && this.webAttached && nextUrl !== this.loadedEmbedUrl) {
      this.loadedEmbedUrl = nextUrl;
      try {
        this.webController.loadUrl(nextUrl);
      } catch {
        // Web component will load onAppear
      }
    }
  }

  private async handleCreateNote(): Promise<void> {
    try {
      const created = await this.store.createNote();
      this.openNote(created.id);
    } catch {
      this.store.showToast('创建笔记失败');
    }
  }

  private async handleDeleteNote(id: string): Promise<void> {
    try {
      await this.store.deleteNote(id);
      if (this.activeNoteId === id) {
        this.activeNoteId = '';
        this.loadedEmbedUrl = '';
      }
      this.store.showToast('已删除笔记');
    } catch {
      this.store.showToast('删除失败');
    }
  }

  @Builder
  private SwipeDeleteNoteButton(id: string) {
    Button({ type: ButtonType.Normal, stateEffect: true }) {
      Image($r('app.media.ic_trash'))
        .width(20)
        .height(20)
        .fillColor('#FFFFFF')
    }
    .width(72)
    .height('100%')
    .backgroundColor(this.palette.danger)
    .borderRadius({ topRight: 10, bottomRight: 10 })
    .onClick(() => {
      void this.handleDeleteNote(id);
    })
  }

  @Builder
  private NotesListPane() {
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

        Text('笔记')
          .fontSize(17)
          .fontWeight(FontWeight.Medium)
          .fontColor(this.palette.textPrimary)
          .layoutWeight(1)

        Button({ type: ButtonType.Normal, stateEffect: true }) {
          Image($r('app.media.ic_add'))
            .width(22)
            .height(22)
            .fillColor(this.palette.textPrimary)
        }
        .width(38)
        .height(38)
        .borderRadius(8)
        .backgroundColor(Color.Transparent)
        .onClick(() => {
          void this.handleCreateNote();
        })
      }
      .width('100%')
      .height(54)
      .padding({ left: 12, right: 12 })
      .backgroundColor(this.palette.bgSurface)
      .border({ width: { bottom: 1 }, color: this.palette.borderSubtle })

      // Search input
      TextInput({ text: this.searchQuery, placeholder: '搜索笔记' })
        .height(40)
        .fontSize(14)
        .fontColor(this.palette.textPrimary)
        .placeholderColor(this.palette.textMuted)
        .backgroundColor(this.palette.bgSurface)
        .borderRadius(10)
        .padding({ left: 14, right: 14 })
        .margin({ left: 16, right: 16, top: 12, bottom: 8 })
        .onChange((val: string) => {
          this.store.setNoteSearchQuery(val);
        })

      // Search results or regular list
      if (this.searchQuery.trim().length > 0) {
        if (this.searchError) {
          Column() {
            Text(this.searchError)
              .fontSize(14)
              .fontColor(this.palette.textMuted)
          }
          .layoutWeight(1)
          .width('100%')
          .justifyContent(FlexAlign.Center)
          .alignItems(HorizontalAlign.Center)
        } else if (this.searching && this.searchHits.length === 0) {
          Column() {
            Text('搜索中…')
              .fontSize(14)
              .fontColor(this.palette.textMuted)
          }
          .layoutWeight(1)
          .width('100%')
          .justifyContent(FlexAlign.Center)
          .alignItems(HorizontalAlign.Center)
        } else if (this.searchHits.length === 0) {
          Column() {
            Text('没有匹配的笔记')
              .fontSize(14)
              .fontColor(this.palette.textMuted)
          }
          .layoutWeight(1)
          .width('100%')
          .justifyContent(FlexAlign.Center)
          .alignItems(HorizontalAlign.Center)
        } else {
          List({ space: 8 }) {
            ForEach(
              this.searchHits,
              (hit: NoteSearchHit) => {
                ListItem() {
                  Column({ space: 4 }) {
                    Text(hit.title || '未命名笔记')
                      .fontSize(15)
                      .fontWeight(FontWeight.Medium)
                      .fontColor(this.palette.textPrimary)
                      .maxLines(1)
                      .textOverflow({ overflow: TextOverflow.Ellipsis })
                    if (hit.matches.length > 0) {
                      Text(hit.matches[0].snippet)
                        .fontSize(12)
                        .fontColor(this.palette.textMuted)
                        .maxLines(2)
                        .textOverflow({ overflow: TextOverflow.Ellipsis })
                    }
                  }
                  .width('100%')
                  .alignItems(HorizontalAlign.Start)
                  .padding({ left: 16, right: 16, top: 12, bottom: 12 })
                  .backgroundColor(
                    this.activeNoteId === hit.id ? this.palette.accentSoft : this.palette.bgSurface
                  )
                  .borderRadius(10)
                  .onClick(() => {
                    const m = hit.matches.length > 0 ? hit.matches[0] : undefined;
                    this.openNote(
                      hit.id,
                      this.searchQuery.trim(),
                      m ? m.start : -1,
                      m ? m.end : -1
                    );
                  })
                }
              },
              (hit: NoteSearchHit) => `${hit.id}_${hit.matches.length}`
            )
          }
          .layoutWeight(1)
          .width('100%')
          .padding({ left: 16, right: 16, top: 4, bottom: 12 })
        }
      } else if (this.loadingNotes && this.notes.length === 0) {
        Column() {
          LoadingProgress()
            .width(32)
            .height(32)
            .color(this.palette.accent)
        }
        .layoutWeight(1)
        .width('100%')
        .justifyContent(FlexAlign.Center)
      } else if (this.notes.length === 0) {
        Column({ space: 14 }) {
          Image($r('app.media.ic_note'))
            .width(44)
            .height(44)
            .fillColor(this.palette.textMuted)
          Text('还没有笔记')
            .fontSize(14)
            .fontColor(this.palette.textSecondary)
          Button({ type: ButtonType.Capsule, stateEffect: true }) {
            Text('新建笔记')
              .fontSize(14)
              .fontWeight(FontWeight.Medium)
              .fontColor(this.palette.onAccent)
              .padding({ left: 20, right: 20, top: 8, bottom: 8 })
          }
          .backgroundColor(this.palette.accent)
          .onClick(() => {
            void this.handleCreateNote();
          })
        }
        .layoutWeight(1)
        .width('100%')
        .justifyContent(FlexAlign.Center)
        .alignItems(HorizontalAlign.Center)
      } else {
        List({ space: 8 }) {
          ForEach(
            this.notes,
            (note: NoteListItem) => {
              ListItem() {
                Row() {
                  Text(note.title || '未命名笔记')
                    .fontSize(15)
                    .fontWeight(FontWeight.Medium)
                    .fontColor(this.palette.textPrimary)
                    .maxLines(1)
                    .textOverflow({ overflow: TextOverflow.Ellipsis })
                    .layoutWeight(1)
                    .margin({ right: 12 })
                  Text(formatNoteRelativeTime(note.updatedAt))
                    .fontSize(12)
                    .fontColor(this.palette.textMuted)
                }
                .width('100%')
                .padding({ left: 16, right: 16, top: 14, bottom: 14 })
                .backgroundColor(
                  this.activeNoteId === note.id ? this.palette.accentSoft : this.palette.bgSurface
                )
                .borderRadius(10)
                .border({
                  width: this.activeNoteId === note.id ? 1 : 0,
                  color: this.activeNoteId === note.id ? this.palette.accent : Color.Transparent,
                })
                .onClick(() => {
                  this.openNote(note.id);
                })
              }
              .swipeAction({
                end: {
                  builder: () => {
                    this.SwipeDeleteNoteButton(note.id);
                  },
                },
              })
            },
            (note: NoteListItem) => `${note.id}_${note.title}_${note.updatedAt}`
          )
        }
        .layoutWeight(1)
        .width('100%')
        .padding({ left: 16, right: 16, top: 4, bottom: 12 })
      }
    }
    .width(this.showSplit ? this.listPaneWidth : '100%')
    .height('100%')
    .backgroundColor(this.palette.bgPrimary)
  }

  @Builder
  private NoteEditorPane() {
    if (this.activeNoteId.length === 0) {
      Column({ space: 12 }) {
        Image($r('app.media.ic_note'))
          .width(42)
          .height(42)
          .fillColor(this.palette.textMuted)
        Text('选择一篇笔记开始协同编辑')
          .fontSize(15)
          .fontWeight(FontWeight.Medium)
          .fontColor(this.palette.textPrimary)
        Button({ type: ButtonType.Capsule, stateEffect: true }) {
          Text('新建笔记')
            .fontSize(13)
            .fontWeight(FontWeight.Medium)
            .fontColor(this.palette.onAccent)
            .padding({ left: 18, right: 18, top: 8, bottom: 8 })
        }
        .backgroundColor(this.palette.accent)
        .onClick(() => {
          void this.handleCreateNote();
        })
      }
      .layoutWeight(1)
      .height('100%')
      .justifyContent(FlexAlign.Center)
      .alignItems(HorizontalAlign.Center)
      .backgroundColor(this.palette.bgPrimary)
    } else {
      Column() {
        Row({ space: 8 }) {
          if (!this.showSplit) {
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
              this.activeNoteId = '';
              this.loadedEmbedUrl = '';
              void this.store.loadNotes();
            })
          }

          Text('编辑中')
            .fontSize(14)
            .fontColor(this.palette.textSecondary)
            .layoutWeight(1)

          if (this.webLoading) {
            LoadingProgress()
              .width(18)
              .height(18)
              .color(this.palette.accent)
          }

          Button({ type: ButtonType.Normal, stateEffect: true }) {
            Image($r('app.media.ic_refresh'))
              .width(18)
              .height(18)
              .fillColor(this.palette.textSecondary)
          }
          .width(34)
          .height(34)
          .borderRadius(8)
          .backgroundColor(Color.Transparent)
          .onClick(() => {
            try {
              this.webController.refresh();
            } catch {
              // ignore
            }
          })
        }
        .width('100%')
        .height(48)
        .padding({ left: 12, right: 12 })
        .backgroundColor(this.palette.bgSurface)
        .border({ width: { bottom: 1 }, color: this.palette.borderSubtle })

        Web({ src: this.computeEmbedUrl(), controller: this.webController })
          .javaScriptAccess(true)
          .domStorageAccess(true)
          .databaseAccess(true)
          .mixedMode(MixedMode.Compatible)
          .layoutWeight(1)
          .width('100%')
          .onControllerAttached(() => {
            this.webAttached = true;
            this.loadedEmbedUrl = this.computeEmbedUrl();
          })
          .onPageBegin(() => {
            this.webLoading = true;
          })
          .onPageEnd(() => {
            this.webLoading = false;
          })
      }
      .layoutWeight(1)
      .height('100%')
      .backgroundColor(this.palette.bgPrimary)
    }
  }

  build() {
    if (this.showSplit) {
      Row() {
        this.NotesListPane()
        Row()
          .width(this.hingeGap)
          .height('100%')
          .backgroundColor(this.hingeGap > 4 ? this.palette.bgPrimary : this.palette.borderSubtle)
        this.NoteEditorPane()
      }
      .width('100%')
      .height('100%')
    } else if (this.activeNoteId.length > 0) {
      this.NoteEditorPane()
    } else {
      this.NotesListPane()
    }
  }
}
