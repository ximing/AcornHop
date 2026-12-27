// Match the existing /notes/embed WebView contract. Only expose postMessage to ArkWeb.
interface EditorMessage {
  type?: string;
}

export const EDITOR_BRIDGE_NAME: string = 'ReactNativeWebView';

interface OriginRule {
  scheme: string;
  host: string;
  port: string;
  path: string;
}

interface BridgePermission {
  urlPermissionList: OriginRule[];
}

interface PermissionConfig {
  javascriptProxyPermission: BridgePermission;
}

export function editorPermission(rule: OriginRule): string {
  const config: PermissionConfig = {
    javascriptProxyPermission: { urlPermissionList: [rule] },
  };
  return JSON.stringify(config);
}

export class NoteEditorBridge {
  private onBack: () => void;

  constructor(onBack: () => void) {
    this.onBack = onBack;
  }

  postMessage(message: string): void {
    let data: EditorMessage | null;
    try {
      data = JSON.parse(message) as EditorMessage | null;
    } catch {
      return;
    }
    if (data?.type === 'back') {
      this.onBack();
    }
  }
}
