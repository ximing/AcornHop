import { Configuration, ConfigurationConstant, UIAbility, Want } from '@kit.AbilityKit';
import { display, KeyboardAvoidMode, window } from '@kit.ArkUI';
import { projectHinge, Rect } from '../model/Viewport';
import { AppStore } from '../services/AppStore';
import { readIncomingSystemShare } from '../services/PlatformService';
import { OIDC_CALLBACK_PREFIX } from '../services/Oidc';

export default class EntryAbility extends UIAbility {
  private mainWindow: window.Window | null = null;
  private shareSeq: number = 0;

  onCreate(want: Want): void {
    this.syncSystemColorMode(this.context.config);
    void AppStore.getInstance().init(this.context);
    void this.handleIncomingWant(want);
  }

  onNewWant(want: Want): void {
    void this.handleIncomingWant(want);
  }

  private async handleIncomingWant(want: Want): Promise<void> {
    const uri = want.uri ?? '';
    if (uri.startsWith(OIDC_CALLBACK_PREFIX)) {
      AppStorage.setOrCreate('oidcCallback', uri);
    }
    if (
      want.action === 'ohos.want.action.sendData' ||
      want.action === 'ohos.want.action.sendMultipleData'
    ) {
      const seq = ++this.shareSeq;
      const payload = await readIncomingSystemShare(want);
      if (seq === this.shareSeq && payload) {
        AppStore.getInstance().setPendingShare(payload);
      }
    }
  }

  onConfigurationUpdate(config: Configuration): void {
    this.syncSystemColorMode(config);
    this.measureWindow();
  }

  private syncSystemColorMode(config: Configuration): void {
    const isDark = config.colorMode === ConfigurationConstant.ColorMode.COLOR_MODE_DARK;
    AppStorage.setOrCreate('systemDark', isDark);
  }

  private measureWindow = (): void => {
    const win = this.mainWindow;
    if (!win) {
      return;
    }
    try {
      const props = win.getWindowProperties();
      const density = win.getUIContext().vp2px(1) || 1;
      this.updateViewportMetrics(win, props, density);
    } catch {
      // Ignore transient races during rotation / fold / window teardown
    }
  };

  private updateViewportMetrics(
    win: window.Window,
    props: window.WindowProperties,
    density: number
  ): void {
    let insetLeftPx = 0;
    let insetTopPx = 0;
    let insetRightPx = 0;
    let insetBottomPx = 0;

    const avoidTypes: window.AvoidAreaType[] = [
      window.AvoidAreaType.TYPE_SYSTEM,
      window.AvoidAreaType.TYPE_CUTOUT,
      window.AvoidAreaType.TYPE_NAVIGATION_INDICATOR,
    ];
    for (let i = 0; i < avoidTypes.length; i++) {
      try {
        const area = win.getWindowAvoidArea(avoidTypes[i]);
        insetLeftPx = Math.max(insetLeftPx, area.leftRect.width);
        insetRightPx = Math.max(insetRightPx, area.rightRect.width);
        insetTopPx = Math.max(insetTopPx, area.topRect.height);
        insetBottomPx = Math.max(insetBottomPx, area.bottomRect.height);
      } catch {
        // Optional on external displays
      }
    }

    const creases: Rect[] = [];
    let isHalfFolded = false;
    try {
      if (display.isFoldable()) {
        const foldStatus = display.getFoldStatus();
        isHalfFolded = foldStatus === display.FoldStatus.FOLD_STATUS_HALF_FOLDED;
        if (foldStatus !== display.FoldStatus.FOLD_STATUS_FOLDED) {
          const region = display.getCurrentFoldCreaseRegion();
          if (region.displayId === props.displayId) {
            for (let i = 0; i < region.creaseRects.length; i++) {
              const r = region.creaseRects[i];
              creases.push({
                left: r.left,
                top: r.top,
                width: r.width,
                height: r.height,
              });
            }
          }
        }
      }
    } catch {
      // Fall back to window size-based breakpoints
    }

    const bounds = props.windowRect;
    const contentWidthPx = Math.max(0, bounds.width - insetLeftPx - insetRightPx);
    const contentHeightPx = Math.max(0, bounds.height - insetTopPx - insetBottomPx);
    const contentRect: Rect = {
      left: bounds.left + insetLeftPx,
      top: bounds.top + insetTopPx,
      width: contentWidthPx,
      height: contentHeightPx,
    };

    const hinge = projectHinge(contentRect, creases, density);

    AppStorage.setOrCreate('insetLeft', insetLeftPx / density);
    AppStorage.setOrCreate('insetRight', insetRightPx / density);
    AppStorage.setOrCreate('insetTop', insetTopPx / density);
    AppStorage.setOrCreate('insetBottom', insetBottomPx / density);
    AppStorage.setOrCreate('windowWidthVp', contentWidthPx / density);
    AppStorage.setOrCreate('windowHeightVp', contentHeightPx / density);
    AppStorage.setOrCreate('hingeX', hinge.x);
    AppStorage.setOrCreate('hingeY', hinge.y);
    AppStorage.setOrCreate('hingeWidth', hinge.width);
    AppStorage.setOrCreate('hingeHeight', hinge.height);
    AppStorage.setOrCreate('isHalfFolded', isHalfFolded);
  }

  async onWindowStageCreate(windowStage: window.WindowStage): Promise<void> {
    try {
      const win = windowStage.getMainWindowSync();
      this.mainWindow = win;
      await win.setWindowLayoutFullScreen(true).catch(() => {});
      await windowStage.loadContent('pages/Index');
      if (this.mainWindow !== win) {
        return;
      }
      this.measureWindow();
      try {
        win.on('windowRectChange', this.measureWindow);
        win.on('avoidAreaChange', this.measureWindow);
        win.getUIContext().setKeyboardAvoidMode(KeyboardAvoidMode.RESIZE_WITH_CARET);
        if (display.isFoldable()) {
          display.on('foldStatusChange', this.measureWindow);
          display.on('foldDisplayModeChange', this.measureWindow);
        }
      } catch {
        console.warn('[ZenSend] Window event listeners partially unavailable');
      }
    } catch (err) {
      console.error('[ZenSend] Failed to load main page:', err);
    }
  }

  onWindowStageDestroy(): void {
    const win = this.mainWindow;
    this.mainWindow = null;
    try {
      if (display.isFoldable()) {
        display.off('foldStatusChange', this.measureWindow);
        display.off('foldDisplayModeChange', this.measureWindow);
      }
      if (win) {
        win.off('windowRectChange', this.measureWindow);
        win.off('avoidAreaChange', this.measureWindow);
      }
    } catch {
      // ignore teardown errors
    }
  }

  onForeground(): void {
    AppStore.getInstance().onForeground();
  }

  onBackground(): void {
    AppStore.getInstance().onBackground();
  }
}
