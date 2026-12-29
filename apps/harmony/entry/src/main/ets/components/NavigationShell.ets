import { AppSection, AuthUser } from '../model/Types';
import { ThemePalette } from '../theme/ThemeTokens';
import { AppStore } from '../services/AppStore';

interface NavEntry {
  section: AppSection;
  label: string;
  icon: Resource;
}

const NAV_ENTRIES: NavEntry[] = [
  { section: 'transfers', label: '文件传输', icon: $r('sys.symbol.arrow_left_arrow_right') },
  { section: 'notes', label: '笔记', icon: $r('sys.symbol.notepad') },
];

@Component
export struct NavigationShell {
  @Prop palette: ThemePalette;
  @Prop isDark: boolean = false;
  @Prop user: AuthUser | null = null;
  @Prop activeSection: AppSection = 'transfers';
  @Prop socketConnected: boolean = false;
  @Prop mode: 'drawer' | 'rail' | 'sidebar' = 'sidebar';
  @Prop panelWidth: number = 228;
  @Prop insetTop: number = 0;
  @Prop insetBottom: number = 0;

  onSelectSection: (section: AppSection) => void = () => {};
  onCloseDrawer: () => void = () => {};

  private store: AppStore = AppStore.getInstance();

  private getDisplayName(): string {
    if (this.user?.nickname && this.user.nickname.length > 0) {
      return this.user.nickname;
    }
    if (this.user?.email) {
      return this.user.email.split('@')[0];
    }
    return 'User';
  }

  private getInitial(): string {
    const email = this.user?.email || '';
    return email.length > 0 ? email.charAt(0).toUpperCase() : '?';
  }

  @Builder
  private AvatarCircle(size: number) {
    if (this.user?.avatarUrl) {
      Image(this.user.avatarUrl)
        .width(size)
        .height(size)
        .borderRadius(size / 2)
        .objectFit(ImageFit.Cover)
    } else {
      Stack() {
        Text(this.getInitial())
          .fontSize(Math.round(size * 0.4))
          .fontWeight(FontWeight.Medium)
          .fontColor(this.palette.accent)
      }
      .width(size)
      .height(size)
      .borderRadius(size / 2)
      .backgroundColor(this.palette.accentSoft)
    }
  }

  build() {
    if (this.mode === 'rail') {
      // Compact vertical icon rail for foldable unfolded / medium screens
      Column() {
        Column({ space: 6 }) {
          this.AvatarCircle(36)
          Row()
            .width(7)
            .height(7)
            .borderRadius(3.5)
            .backgroundColor(this.socketConnected ? this.palette.success : this.palette.danger)
        }
        .padding({ top: 14, bottom: 16 })
        .onClick(() => {
          this.onSelectSection('settings');
        })

        Column({ space: 6 }) {
          ForEach(
            NAV_ENTRIES,
            (item: NavEntry) => {
              Column({ space: 3 }) {
                SymbolGlyph(item.icon)
                  .fontSize(22)
                  .fontColor([this.activeSection === item.section ? this.palette.action : this.palette.textSecondary])
                Text(item.section === 'transfers' ? '传输' : item.label)
                  .fontSize(12)
                  .fontColor(
                    this.activeSection === item.section
                      ? this.palette.action
                      : this.palette.textSecondary
                  )
              }
              .width(52)
              .height(58)
              .borderRadius(12)
              .justifyContent(FlexAlign.Center)
              .backgroundColor(
                this.activeSection === item.section ? this.palette.accentSoft : Color.Transparent
              )
              .onClick(() => {
                this.onSelectSection(item.section);
              })
            },
            (item: NavEntry) => item.section
          )
        }

        Blank()

        Column({ space: 8 }) {
          Button({ type: ButtonType.Normal, stateEffect: true }) {
            Image(this.isDark ? $r('app.media.ic_sun') : $r('app.media.ic_moon'))
              .width(20)
              .height(20)
              .fillColor(this.palette.textSecondary)
          }
          .width(44)
          .height(44)
          .borderRadius(10)
          .backgroundColor(Color.Transparent)
          .onClick(() => {
            void this.store.toggleTheme(this.isDark);
          })

          Button({ type: ButtonType.Normal, stateEffect: true }) {
            SymbolGlyph($r('sys.symbol.gearshape'))
              .fontSize(22)
              .fontColor([this.activeSection === 'settings' ? this.palette.action : this.palette.textSecondary])
          }
          .width(44)
          .height(44)
          .borderRadius(10)
          .accessibilityText('设置')
          .backgroundColor(
            this.activeSection === 'settings' ? this.palette.accentSoft : Color.Transparent
          )
          .onClick(() => {
            this.onSelectSection('settings');
          })

          Button({ type: ButtonType.Normal, stateEffect: true }) {
            Image($r('app.media.ic_logout'))
              .width(20)
              .height(20)
              .fillColor(this.palette.textSecondary)
          }
          .width(44)
          .height(44)
          .borderRadius(10)
          .backgroundColor(Color.Transparent)
          .onClick(() => {
            void this.store.logout();
          })
        }
        .padding({ bottom: 12 })
      }
      .width(this.panelWidth)
      .height('100%')
      .backgroundColor(this.palette.bgSurface)
      .border({ width: { right: 1 }, color: this.palette.borderSubtle })
      .alignItems(HorizontalAlign.Center)
    } else {
      // Full Sidebar (tablet expanded) or Slide-over Drawer (phone compact)
      Column() {
        Row({ space: 10 }) {
          Image($r('app.media.acornhop'))
            .width(40)
            .height(40)
            .accessibilityLevel('no')
          Column({ space: 1 }) {
            Text('搬栗鼠')
              .fontSize(18)
              .fontWeight(FontWeight.Bold)
              .fontColor(this.palette.textPrimary)
            Text('AcornHop')
              .fontSize(12)
              .fontWeight(FontWeight.Medium)
              .fontColor(this.palette.brandWarm)
          }
          .alignItems(HorizontalAlign.Start)
        }
        .width('100%')
        .padding({ left: 16, right: 16, top: 18, bottom: 6 })

        // User info row
        Row({ space: 12 }) {
          this.AvatarCircle(38)
          Column({ space: 2 }) {
            Text(this.getDisplayName())
              .fontSize(15)
              .fontWeight(FontWeight.Medium)
              .fontColor(this.palette.textPrimary)
              .maxLines(1)
              .textOverflow({ overflow: TextOverflow.Ellipsis })
            Row({ space: 5 }) {
              Row()
                .width(6)
                .height(6)
                .borderRadius(3)
                .backgroundColor(this.socketConnected ? this.palette.success : this.palette.danger)
              Text(this.socketConnected ? '实时同步在线' : '离线')
                .fontSize(11)
                .fontColor(this.palette.textSecondary)
            }
          }
          .layoutWeight(1)
          .alignItems(HorizontalAlign.Start)
        }
        .width('100%')
        .padding({ left: 16, right: 16, top: 16, bottom: 16 })
        .border({ width: { bottom: 1 }, color: this.palette.borderSubtle })
        .onClick(() => {
          this.onSelectSection('settings');
          this.onCloseDrawer();
        })

        // Primary navigation items
        Column({ space: 4 }) {
          ForEach(
            NAV_ENTRIES,
            (item: NavEntry) => {
              Row({ space: 12 }) {
                SymbolGlyph(item.icon)
                  .fontSize(22)
                  .fontColor([this.activeSection === item.section ? this.palette.action : this.palette.textPrimary])
                Text(item.label)
                  .fontSize(15)
                  .fontWeight(
                    this.activeSection === item.section ? FontWeight.Medium : FontWeight.Regular
                  )
                  .fontColor(
                    this.activeSection === item.section
                      ? this.palette.action
                      : this.palette.textPrimary
                  )
              }
              .width('100%')
              .height(44)
              .padding({ left: 14, right: 14 })
              .borderRadius(10)
              .backgroundColor(
                this.activeSection === item.section ? this.palette.accentSoft : Color.Transparent
              )
              .onClick(() => {
                this.onSelectSection(item.section);
                this.onCloseDrawer();
              })
            },
            (item: NavEntry) => item.section
          )
        }
        .width('100%')
        .padding({ left: 10, right: 10, top: 12 })

        Blank()

        // Account actions
        Column({ space: 4 }) {
          Row({ space: 12 }) {
            Image(this.isDark ? $r('app.media.ic_sun') : $r('app.media.ic_moon'))
              .width(20)
              .height(20)
              .fillColor(this.palette.textPrimary)
            Text(this.isDark ? '浅色模式' : '深色模式')
              .fontSize(15)
              .fontColor(this.palette.textPrimary)
          }
          .width('100%')
          .height(44)
          .padding({ left: 14, right: 14 })
          .borderRadius(10)
          .onClick(() => {
            void this.store.toggleTheme(this.isDark);
            this.onCloseDrawer();
          })

          Row({ space: 12 }) {
            SymbolGlyph($r('sys.symbol.gearshape'))
              .fontSize(22)
              .fontColor([this.activeSection === 'settings' ? this.palette.action : this.palette.textPrimary])
            Text('设置')
              .fontSize(15)
              .fontColor(
                this.activeSection === 'settings'
                  ? this.palette.action
                  : this.palette.textPrimary
              )
          }
          .width('100%')
          .height(44)
          .padding({ left: 14, right: 14 })
          .borderRadius(10)
          .backgroundColor(
            this.activeSection === 'settings' ? this.palette.accentSoft : Color.Transparent
          )
          .onClick(() => {
            this.onSelectSection('settings');
            this.onCloseDrawer();
          })

          Row({ space: 12 }) {
            Image($r('app.media.ic_logout'))
              .width(20)
              .height(20)
              .fillColor(this.palette.textPrimary)
            Text('退出登录')
              .fontSize(15)
              .fontColor(this.palette.textPrimary)
          }
          .width('100%')
          .height(44)
          .padding({ left: 14, right: 14 })
          .borderRadius(10)
          .onClick(() => {
            this.onCloseDrawer();
            void this.store.logout();
          })
        }
        .width('100%')
        .padding({ left: 10, right: 10, bottom: 16 })
      }
      .width(this.panelWidth)
      .height('100%')
      .padding(
        this.mode === 'drawer'
          ? { top: this.insetTop, bottom: this.insetBottom }
          : { top: 0, bottom: 0 }
      )
      .backgroundColor(this.palette.bgSurface)
      .border(
        this.mode === 'sidebar'
          ? { width: { right: 1 }, color: this.palette.borderSubtle }
          : { width: 0 }
      )
    }
  }
}
