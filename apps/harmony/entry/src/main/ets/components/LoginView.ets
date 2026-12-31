import { common, OpenLinkOptions } from '@kit.AbilityKit';
import { ThemePalette } from '../theme/ThemeTokens';
import { AppStore } from '../services/AppStore';
import { scanQrCode } from '../services/PlatformService';
import { parseQrLoginData } from '../model/QrParser';
import { DEFAULT_SERVER_URL } from '../model/Formatters';

@Component
export struct LoginView {
  @Prop palette: ThemePalette;
  @Prop windowWidthVp: number = 390;
  @Prop insetTop: number = 0;
  @Prop insetBottom: number = 0;
  @Prop initialServerUrl: string = DEFAULT_SERVER_URL;

  @State serverUrl: string = DEFAULT_SERVER_URL;
  @State email: string = '';
  @State password: string = '';
  @State isRegisterMode: boolean = false;
  @State isLoading: boolean = false;
  @State errorMessage: string = '';
  @StorageLink('oidcCallback') @Watch('onOidcCallback') oidcCallback: string = '';

  private store: AppStore = AppStore.getInstance();

  aboutToAppear(): void {
    this.serverUrl = this.initialServerUrl || this.store.serverUrl || DEFAULT_SERVER_URL;
    if (this.oidcCallback.length > 0) {
      this.onOidcCallback();
    }
  }

  private onOidcCallback(): void {
    const uri = this.oidcCallback;
    if (uri.length === 0) {
      return;
    }
    AppStorage.setOrCreate('oidcCallback', '');
    void this.finishOidc(uri);
  }

  private async finishOidc(uri: string): Promise<void> {
    this.isLoading = true;
    this.errorMessage = '';
    try {
      await this.store.completeOidc(uri);
    } catch (err) {
      this.errorMessage = err instanceof Error ? err.message : '统一账号登录没有完成';
    } finally {
      this.isLoading = false;
    }
  }

  private async handleOidc(): Promise<void> {
    this.isLoading = true;
    this.errorMessage = '';
    try {
      const enabled = await this.store.oidcEnabled(this.serverUrl);
      if (!enabled) {
        this.errorMessage = '这台服务器没有开启统一登录';
        return;
      }
      const url = this.store.beginOidc(this.serverUrl);
      const context = this.getUIContext().getHostContext() as common.UIAbilityContext;
      const options: OpenLinkOptions = { appLinkingOnly: false };
      await context.openLink(url, options);
    } catch (err) {
      this.errorMessage = err instanceof Error ? err.message : '统一账号登录没有完成';
    } finally {
      this.isLoading = false;
    }
  }

  private async handleSubmit(): Promise<void> {
    if (!this.email.trim() || !this.password) {
      this.errorMessage = '请填写邮箱和密码';
      return;
    }
    this.isLoading = true;
    this.errorMessage = '';
    try {
      if (this.isRegisterMode) {
        await this.store.register(this.email.trim(), this.password, this.serverUrl);
      } else {
        await this.store.login(this.email.trim(), this.password, this.serverUrl);
      }
    } catch (err) {
      this.errorMessage = err instanceof Error ? err.message : '登录失败，请检查账号或服务器地址';
    } finally {
      this.isLoading = false;
    }
  }

  private async handleScanQr(): Promise<void> {
    const context = this.getUIContext().getHostContext() as common.UIAbilityContext;
    this.errorMessage = '';
    try {
      const raw = await scanQrCode(context);
      if (!raw) {
        return;
      }
      const parsed = parseQrLoginData(raw);
      if (!parsed) {
        this.errorMessage = '无效的搬栗鼠登录二维码';
        return;
      }
      this.isLoading = true;
      await this.store.loginWithQr(parsed.tokens, parsed.serverUrl);
    } catch (err) {
      const msg = err instanceof Error ? err.message : '';
      if (msg && !msg.toLowerCase().includes('cancel')) {
        this.errorMessage = msg;
      }
    } finally {
      this.isLoading = false;
    }
  }

  @Builder
  private BrandBlock() {
    Column({ space: 8 }) {
      Image($r('app.media.mascot_hop'))
        .width(this.windowWidthVp >= 840 ? 244 : 130)
        .height(this.windowWidthVp >= 840 ? 206 : 104)
        .objectFit(ImageFit.Contain)
        .accessibilityLevel('no')
      Row({ space: 10 }) {
        Text('搬栗鼠')
          .fontSize(28)
          .fontWeight(FontWeight.Bold)
          .fontColor(this.palette.textPrimary)
        Text('AcornHop')
          .fontSize(19)
          .fontWeight(FontWeight.Bold)
          .fontColor(this.palette.brandWarm)
      }
      Text(this.isRegisterMode ? '创建账号，连接你的设备' : '传文件，发文字，随手记笔记')
        .fontSize(14)
        .fontColor(this.palette.textSecondary)
        .textAlign(TextAlign.Center)
    }
    .alignItems(HorizontalAlign.Center)
  }

  @Builder
  private FormBlock() {
    Column({ space: 14 }) {
      if (this.errorMessage.length > 0) {
        Row() {
          Text(this.errorMessage)
            .fontSize(13)
            .fontColor(this.palette.danger)
            .textAlign(TextAlign.Center)
            .width('100%')
        }
        .width('100%')
        .padding({ left: 12, right: 12, top: 10, bottom: 10 })
        .backgroundColor(this.palette.accentSoft)
        .borderRadius(8)
      }

      Column({ space: 6 }) {
        Text('服务器地址')
          .fontSize(12)
          .fontColor(this.palette.textSecondary)
          .margin({ left: 4 })
        TextInput({ text: this.serverUrl, placeholder: DEFAULT_SERVER_URL })
          .height(46)
          .fontSize(14)
          .fontColor(this.palette.textPrimary)
          .placeholderColor(this.palette.textMuted)
          .backgroundColor(this.palette.bgSurface)
          .border({ width: 1, color: this.palette.borderDefault, radius: 10 })
          .padding({ left: 14, right: 14 })
          .onChange((val: string) => {
            this.serverUrl = val;
          })
      }
      .alignItems(HorizontalAlign.Start)
      .width('100%')

      if (!this.isRegisterMode) {
        Button({ type: ButtonType.Normal, stateEffect: true }) {
          Text('统一登录')
            .fontSize(15)
            .fontWeight(FontWeight.Medium)
            .fontColor(this.palette.accent)
        }
        .width('100%')
        .height(46)
        .backgroundColor(this.palette.accentSoft)
        .borderRadius(10)
        .enabled(!this.isLoading)
        .opacity(this.isLoading ? 0.7 : 1)
        .onClick(() => {
          void this.handleOidc();
        })
      }

      Column({ space: 6 }) {
        Text('邮箱')
          .fontSize(12)
          .fontColor(this.palette.textSecondary)
          .margin({ left: 4 })
        TextInput({ text: this.email, placeholder: 'your@email.com' })
          .type(InputType.Email)
          .height(46)
          .fontSize(14)
          .fontColor(this.palette.textPrimary)
          .placeholderColor(this.palette.textMuted)
          .backgroundColor(this.palette.bgSurface)
          .border({ width: 1, color: this.palette.borderDefault, radius: 10 })
          .padding({ left: 14, right: 14 })
          .onChange((val: string) => {
            this.email = val;
          })
      }
      .alignItems(HorizontalAlign.Start)
      .width('100%')

      Column({ space: 6 }) {
        Text('密码')
          .fontSize(12)
          .fontColor(this.palette.textSecondary)
          .margin({ left: 4 })
        TextInput({ text: this.password, placeholder: '请输入密码' })
          .type(InputType.Password)
          .height(46)
          .fontSize(14)
          .fontColor(this.palette.textPrimary)
          .placeholderColor(this.palette.textMuted)
          .backgroundColor(this.palette.bgSurface)
          .border({ width: 1, color: this.palette.borderDefault, radius: 10 })
          .padding({ left: 14, right: 14 })
          .onChange((val: string) => {
            this.password = val;
          })
          .onSubmit(() => {
            void this.handleSubmit();
          })
      }
      .alignItems(HorizontalAlign.Start)
      .width('100%')

      Button({ type: ButtonType.Normal, stateEffect: true }) {
        Row({ space: 8 }) {
          if (this.isLoading) {
            LoadingProgress()
              .width(18)
              .height(18)
              .color(this.palette.onAuthPrimary)
          }
          Text(this.isRegisterMode ? '注册并登录' : '登录')
            .fontSize(15)
            .fontWeight(FontWeight.Bold)
            .fontColor(this.palette.onAuthPrimary)
        }
      }
      .width('100%')
      .height(46)
      .backgroundColor(this.palette.authPrimary)
      .borderRadius(10)
      .margin({ top: 4 })
      .enabled(!this.isLoading)
      .opacity(this.isLoading ? 0.7 : 1)
      .onClick(() => {
        void this.handleSubmit();
      })

      Button({ type: ButtonType.Normal, stateEffect: true }) {
        Row({ space: 8 }) {
          Image($r('app.media.ic_scan'))
            .width(18)
            .height(18)
            .fillColor(this.palette.accent)
          Text('扫码登录')
            .fontSize(14)
            .fontWeight(FontWeight.Medium)
            .fontColor(this.palette.accent)
        }
      }
      .width('100%')
      .height(44)
      .backgroundColor(this.palette.authSecondary)
      .borderRadius(10)
      .enabled(!this.isLoading)
      .onClick(() => {
        void this.handleScanQr();
      })

      Row({ space: 6 }) {
        Text(this.isRegisterMode ? '已有账号？' : '还没有账号？')
          .fontSize(13)
          .fontColor(this.palette.textSecondary)
        Text(this.isRegisterMode ? '返回登录' : '立即注册')
          .fontSize(13)
          .fontWeight(FontWeight.Medium)
          .fontColor(this.palette.accent)
          .onClick(() => {
            this.isRegisterMode = !this.isRegisterMode;
            this.errorMessage = '';
          })
      }
      .justifyContent(FlexAlign.Center)
      .width('100%')
      .margin({ top: 4 })
    }
    .width('100%')
  }

  build() {
    Scroll() {
      Column() {
        if (this.windowWidthVp >= 840) {
          // Wide tablet / landscape foldable split login card
          Row({ space: 48 }) {
            Column() {
              this.BrandBlock()
            }
            .layoutWeight(1)
            .justifyContent(FlexAlign.Center)

            Column() {
              this.FormBlock()
            }
            .width(400)
            .padding(28)
            .backgroundColor(this.palette.bgSurface)
            .borderRadius(16)
            .border({ width: 1, color: this.palette.borderSubtle })
          }
          .width('100%')
          .constraintSize({ maxWidth: 880 })
          .padding({ left: 32, right: 32 })
          .alignItems(VerticalAlign.Center)
        } else if (this.windowWidthVp >= 600) {
          // Foldable unfolded / portrait tablet centered card
          Column({ space: 28 }) {
            this.BrandBlock()
            this.FormBlock()
          }
          .width(440)
          .padding(32)
          .backgroundColor(this.palette.bgSurface)
          .borderRadius(16)
          .border({ width: 1, color: this.palette.borderSubtle })
        } else {
          // Straight-bar phone clean full-width layout
          Column({ space: 28 }) {
            this.BrandBlock()
            this.FormBlock()
          }
          .width('100%')
          .padding({ left: 24, right: 24 })
        }
      }
      .width('100%')
      .constraintSize({ minHeight: '100%' })
      .justifyContent(FlexAlign.Center)
      .alignItems(HorizontalAlign.Center)
      .padding({ top: this.insetTop + 24, bottom: this.insetBottom + 24 })
    }
    .width('100%')
    .height('100%')
    .backgroundColor(this.palette.bgAuth)
    .scrollBar(BarState.Off)
  }
}
