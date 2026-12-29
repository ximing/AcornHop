import { AuthUser, DeviceInfo, ThemePreference } from '../model/Types';
import { getDeviceColor, ThemePalette } from '../theme/ThemeTokens';
import { AppStore } from '../services/AppStore';
import { pickPhotos } from '../services/PlatformService';

interface ThemeOption {
  label: string;
  value: ThemePreference;
}

const THEME_OPTIONS: ThemeOption[] = [
  { label: '跟随系统', value: 'system' },
  { label: '浅色', value: 'light' },
  { label: '深色', value: 'dark' },
];

@Component
export struct SettingsView {
  @Prop palette: ThemePalette;
  @Prop @Watch('onUserChanged') user: AuthUser | null = null;
  @Prop serverUrl: string = '';
  @Prop themePreference: ThemePreference = 'system';
  @Prop socketConnected: boolean = false;
  @Prop devices: DeviceInfo[] = [];
  @Prop showBackButton: boolean = false;
  @Prop constrainWidth: boolean = false;

  onBack: () => void = () => {};

  @State nickname: string = '';
  @State savingNickname: boolean = false;
  @State uploadingAvatar: boolean = false;

  private store: AppStore = AppStore.getInstance();

  aboutToAppear(): void {
    this.syncNickname();
    void this.store.loadProfile().catch(() => {});
  }

  private onUserChanged(): void {
    if (!this.savingNickname) {
      this.syncNickname();
    }
  }

  private syncNickname(): void {
    if (this.user?.nickname) {
      this.nickname = this.user.nickname;
    } else if (this.user?.email) {
      this.nickname = this.user.email.split('@')[0];
    } else {
      this.nickname = '';
    }
  }

  private async handleSaveNickname(): Promise<void> {
    this.savingNickname = true;
    try {
      await this.store.updateNickname(this.nickname.trim());
      this.store.showToast('昵称已保存');
    } catch {
      this.store.showToast('保存昵称失败');
    } finally {
      this.savingNickname = false;
    }
  }

  private async handlePickAvatar(): Promise<void> {
    if (this.uploadingAvatar) {
      return;
    }
    try {
      const photos = await pickPhotos(1);
      if (photos.length === 0) {
        return;
      }
      this.uploadingAvatar = true;
      await this.store.uploadAvatar(photos[0]);
      this.store.showToast('头像已更新');
    } catch (err) {
      const msg = err instanceof Error ? err.message : '上传头像失败';
      this.store.showToast(msg);
    } finally {
      this.uploadingAvatar = false;
    }
  }

  private async handleRemoveAvatar(): Promise<void> {
    try {
      await this.store.removeAvatar();
      this.store.showToast('头像已移除');
    } catch {
      this.store.showToast('移除头像失败');
    }
  }

  private getInitial(): string {
    const email = this.user?.email || '';
    return email.length > 0 ? email.charAt(0).toUpperCase() : '?';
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

        Text('设置')
          .fontSize(17)
          .fontWeight(FontWeight.Medium)
          .fontColor(this.palette.textPrimary)
          .layoutWeight(1)
      }
      .width('100%')
      .height(54)
      .padding({ left: 12, right: 12 })
      .backgroundColor(this.palette.bgSurface)
      .border({ width: { bottom: 1 }, color: this.palette.borderSubtle })

      Scroll() {
        Column({ space: 24 }) {
          // Avatar block
          Column({ space: 10 }) {
            Stack({ alignContent: Alignment.BottomEnd }) {
              if (this.user?.avatarUrl) {
                Image(this.user.avatarUrl)
                  .width(96)
                  .height(96)
                  .borderRadius(48)
                  .objectFit(ImageFit.Cover)
              } else {
                Stack() {
                  Text(this.getInitial())
                    .fontSize(36)
                    .fontWeight(FontWeight.Medium)
                    .fontColor(this.palette.accent)
                }
                .width(96)
                .height(96)
                .borderRadius(48)
                .backgroundColor(this.palette.accentSoft)
              }

              Button({ type: ButtonType.Circle, stateEffect: true }) {
                Image($r('app.media.ic_camera'))
                  .width(16)
                  .height(16)
                  .fillColor(this.palette.onAccent)
              }
              .width(32)
              .height(32)
              .backgroundColor(this.palette.accent)
              .enabled(!this.uploadingAvatar)
              .onClick(() => {
                void this.handlePickAvatar();
              })
            }

            if (this.uploadingAvatar) {
              LoadingProgress()
                .width(20)
                .height(20)
                .color(this.palette.accent)
            }

            if (this.user?.avatarUrl) {
              Text('移除头像')
                .fontSize(13)
                .fontColor(this.palette.textMuted)
                .onClick(() => {
                  void this.handleRemoveAvatar();
                })
            }
          }
          .width('100%')
          .alignItems(HorizontalAlign.Center)
          .padding({ top: 8 })

          // Profile card
          Column({ space: 16 }) {
            Column({ space: 8 }) {
              Text('昵称')
                .fontSize(13)
                .fontWeight(FontWeight.Medium)
                .fontColor(this.palette.textSecondary)
              Row({ space: 8 }) {
                TextInput({ text: this.nickname, placeholder: '输入昵称' })
                  .layoutWeight(1)
                  .height(44)
                  .maxLength(50)
                  .fontSize(15)
                  .fontColor(this.palette.textPrimary)
                  .placeholderColor(this.palette.textMuted)
                  .backgroundColor(this.palette.bgElevated)
                  .border({ width: 1, color: this.palette.borderSubtle, radius: 8 })
                  .padding({ left: 12, right: 12 })
                  .onChange((val: string) => {
                    this.nickname = val;
                  })

                Button({ type: ButtonType.Normal, stateEffect: true }) {
                  Text(this.savingNickname ? '...' : '保存')
                    .fontSize(14)
                    .fontWeight(FontWeight.Medium)
                    .fontColor(this.palette.onAccent)
                }
                .height(44)
                .padding({ left: 18, right: 18 })
                .backgroundColor(this.palette.accent)
                .borderRadius(8)
                .enabled(!this.savingNickname)
                .onClick(() => {
                  void this.handleSaveNickname();
                })
              }
              .width('100%')
            }
            .width('100%')
            .alignItems(HorizontalAlign.Start)

            Column({ space: 6 }) {
              Text('邮箱')
                .fontSize(13)
                .fontWeight(FontWeight.Medium)
                .fontColor(this.palette.textSecondary)
              Row() {
                Text(this.user?.email || '')
                  .fontSize(14)
                  .fontColor(this.palette.textMuted)
              }
              .width('100%')
              .padding({ left: 12, right: 12, top: 12, bottom: 12 })
              .backgroundColor(this.palette.bgElevated)
              .borderRadius(8)
            }
            .width('100%')
            .alignItems(HorizontalAlign.Start)

            Column({ space: 6 }) {
              Text('服务器与连接状态')
                .fontSize(13)
                .fontWeight(FontWeight.Medium)
                .fontColor(this.palette.textSecondary)
              Row({ space: 8 }) {
                Row()
                  .width(8)
                  .height(8)
                  .borderRadius(4)
                  .backgroundColor(this.socketConnected ? this.palette.success : this.palette.danger)
                Text(this.serverUrl)
                  .fontSize(14)
                  .fontColor(this.palette.textPrimary)
                  .layoutWeight(1)
                  .maxLines(1)
                  .textOverflow({ overflow: TextOverflow.Ellipsis })
                Text(this.socketConnected ? '在线' : '离线')
                  .fontSize(12)
                  .fontColor(this.socketConnected ? this.palette.success : this.palette.danger)
              }
              .width('100%')
              .padding({ left: 12, right: 12, top: 12, bottom: 12 })
              .backgroundColor(this.palette.bgElevated)
              .borderRadius(8)
            }
            .width('100%')
            .alignItems(HorizontalAlign.Start)
          }
          .width('100%')
          .padding(18)
          .backgroundColor(this.palette.bgSurface)
          .borderRadius(12)

          // Appearance card
          Column({ space: 12 }) {
            Text('外观')
              .fontSize(13)
              .fontWeight(FontWeight.Medium)
              .fontColor(this.palette.textSecondary)

            Row({ space: 8 }) {
              ForEach(
                THEME_OPTIONS,
                (opt: ThemeOption) => {
                  Button({ type: ButtonType.Normal, stateEffect: true }) {
                    Text(opt.label)
                      .fontSize(13)
                      .fontWeight(FontWeight.Medium)
                      .fontColor(
                        this.themePreference === opt.value
                          ? this.palette.accent
                          : this.palette.textSecondary
                      )
                  }
                  .layoutWeight(1)
                  .height(38)
                  .borderRadius(8)
                  .backgroundColor(
                    this.themePreference === opt.value
                      ? this.palette.accentSoft
                      : this.palette.bgElevated
                  )
                  .onClick(() => {
                    void this.store.setThemePreference(opt.value);
                  })
                },
                (opt: ThemeOption) => opt.value
              )
            }
            .width('100%')
          }
          .width('100%')
          .alignItems(HorizontalAlign.Start)
          .padding(18)
          .backgroundColor(this.palette.bgSurface)
          .borderRadius(12)

          // Devices list if available
          if (this.devices.length > 0) {
            Column({ space: 10 }) {
              Text(`已登记设备 (${this.devices.length})`)
                .fontSize(13)
                .fontWeight(FontWeight.Medium)
                .fontColor(this.palette.textSecondary)

              ForEach(
                this.devices,
                (dev: DeviceInfo) => {
                  Row({ space: 10 }) {
                    Row()
                      .width(8)
                      .height(8)
                      .borderRadius(4)
                      .backgroundColor(dev.isOnline ? getDeviceColor(dev.type) : this.palette.textMuted)
                    Text(dev.name || dev.id)
                      .fontSize(14)
                      .fontColor(this.palette.textPrimary)
                      .layoutWeight(1)
                      .maxLines(1)
                      .textOverflow({ overflow: TextOverflow.Ellipsis })
                    Text(dev.type.toUpperCase())
                      .fontSize(11)
                      .fontColor(this.palette.textMuted)
                  }
                  .width('100%')
                  .padding({ top: 6, bottom: 6 })
                },
                (dev: DeviceInfo) => `${dev.id}_${dev.isOnline}`
              )
            }
            .width('100%')
            .alignItems(HorizontalAlign.Start)
            .padding(18)
            .backgroundColor(this.palette.bgSurface)
            .borderRadius(12)
          }

          // Logout action
          Button({ type: ButtonType.Normal, stateEffect: true }) {
            Row({ space: 8 }) {
              Image($r('app.media.ic_logout'))
                .width(18)
                .height(18)
                .fillColor(this.palette.danger)
              Text('退出登录')
                .fontSize(15)
                .fontWeight(FontWeight.Medium)
                .fontColor(this.palette.danger)
            }
          }
          .width('100%')
          .height(46)
          .backgroundColor(this.palette.bgSurface)
          .borderRadius(12)
          .onClick(() => {
            void this.store.logout();
          })
        }
        .width('100%')
        .constraintSize(this.constrainWidth ? { maxWidth: 640 } : {})
        .padding(20)
      }
      .layoutWeight(1)
      .width('100%')
      .scrollBar(BarState.Off)
    }
    .width('100%')
    .height('100%')
    .alignItems(HorizontalAlign.Center)
    .backgroundColor(this.palette.bgPrimary)
  }
}
