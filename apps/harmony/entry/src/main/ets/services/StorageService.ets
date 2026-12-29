import { preferences } from '@kit.ArkData';
import { asset } from '@kit.AssetStoreKit';
import { common } from '@kit.AbilityKit';
import { util } from '@kit.ArkTS';
import { AuthTokens, DownloadProgress, ThemePreference } from '../model/Types';
import { DEFAULT_SERVER_URL, normalizeServerUrl, restoredServerUrl } from '../model/Formatters';

const PREFS_NAME = 'zen_send_prefs';
const KEY_SERVER_URL = 'zen_send_server_url';
const KEY_DEVICE_ID = 'zen_send_device_id';
const KEY_THEME = 'zen_send_theme';
const KEY_DOWNLOADS = 'zen_send_downloads';
const KEY_TOKENS_FALLBACK = 'zen_send_tokens_fallback';
const ASSET_TOKEN_ALIAS = 'plus.aimo.zensend.auth_tokens';

function stringToBytes(value: string): Uint8Array {
  const encoder = new util.TextEncoder();
  return encoder.encodeInto(value);
}

function bytesToString(bytes: Uint8Array): string {
  const decoder = util.TextDecoder.create('utf-8', { ignoreBOM: true });
  return decoder.decodeToString(bytes);
}

function generateRandomId(): string {
  const chars = 'abcdefghijklmnopqrstuvwxyz0123456789';
  let suffix = '';
  for (let i = 0; i < 12; i++) {
    suffix += chars.charAt(Math.floor(Math.random() * chars.length));
  }
  return `harmony-${suffix}`;
}

export class StorageService {
  private prefs: preferences.Preferences | null = null;
  private initialized: boolean = false;

  async init(context: common.Context): Promise<void> {
    if (this.initialized && this.prefs) {
      return;
    }
    this.prefs = await preferences.getPreferences(context, PREFS_NAME);
    this.initialized = true;
  }

  private async getString(key: string, defaultValue: string): Promise<string> {
    if (!this.prefs) {
      return defaultValue;
    }
    try {
      const value = await this.prefs.get(key, defaultValue);
      return typeof value === 'string' ? value : defaultValue;
    } catch {
      return defaultValue;
    }
  }

  private async putString(key: string, value: string): Promise<void> {
    if (!this.prefs) {
      return;
    }
    await this.prefs.put(key, value);
    await this.prefs.flush();
  }

  private async removeKey(key: string): Promise<void> {
    if (!this.prefs) {
      return;
    }
    await this.prefs.delete(key);
    await this.prefs.flush();
  }

  async loadServerUrl(): Promise<string> {
    const raw = await this.getString(KEY_SERVER_URL, DEFAULT_SERVER_URL);
    return restoredServerUrl(raw);
  }

  async saveServerUrl(url: string): Promise<string> {
    const normalized = normalizeServerUrl(url);
    await this.putString(KEY_SERVER_URL, normalized);
    return normalized;
  }

  async loadOrCreateDeviceId(): Promise<string> {
    const existing = await this.getString(KEY_DEVICE_ID, '');
    if (existing.length > 0 && existing.length <= 24) {
      return existing;
    }
    const created = generateRandomId();
    await this.putString(KEY_DEVICE_ID, created);
    return created;
  }

  async loadTheme(): Promise<ThemePreference> {
    const raw = await this.getString(KEY_THEME, 'system');
    if (raw === 'light' || raw === 'dark' || raw === 'system') {
      return raw;
    }
    return 'system';
  }

  async saveTheme(pref: ThemePreference): Promise<void> {
    await this.putString(KEY_THEME, pref);
  }

  async loadDownloads(): Promise<DownloadProgress[]> {
    const raw = await this.getString(KEY_DOWNLOADS, '');
    if (!raw) {
      return [];
    }
    try {
      const parsed = JSON.parse(raw) as DownloadProgress[];
      if (!Array.isArray(parsed)) {
        return [];
      }
      const completed: DownloadProgress[] = [];
      for (let i = 0; i < parsed.length; i++) {
        if (parsed[i].status !== 'downloading') {
          completed.push(parsed[i]);
        }
      }
      return completed;
    } catch {
      return [];
    }
  }

  async saveDownloads(downloads: DownloadProgress[]): Promise<void> {
    const toSave: DownloadProgress[] = [];
    for (let i = 0; i < downloads.length; i++) {
      const d = downloads[i];
      if (d.status === 'completed' && (d.localPath || d.localUri)) {
        toSave.push(d);
      }
    }
    await this.putString(KEY_DOWNLOADS, JSON.stringify(toSave));
  }

  async loadTokens(): Promise<AuthTokens | null> {
    const fromAsset = await this.readAssetSecret();
    const raw = fromAsset !== null ? fromAsset : await this.getString(KEY_TOKENS_FALLBACK, '');
    if (!raw) {
      return null;
    }
    try {
      const parsed = JSON.parse(raw) as AuthTokens;
      if (parsed && parsed.accessToken && parsed.refreshToken && parsed.user) {
        return parsed;
      }
      return null;
    } catch {
      return null;
    }
  }

  async saveTokens(tokens: AuthTokens): Promise<void> {
    const serialized = JSON.stringify(tokens);
    const storedInAsset = await this.writeAssetSecret(serialized);
    if (storedInAsset) {
      await this.removeKey(KEY_TOKENS_FALLBACK);
    } else {
      await this.putString(KEY_TOKENS_FALLBACK, serialized);
    }
  }

  async clearTokens(): Promise<void> {
    await this.deleteAssetSecret();
    await this.removeKey(KEY_TOKENS_FALLBACK);
  }

  private async readAssetSecret(): Promise<string | null> {
    try {
      const query: asset.AssetMap = new Map();
      query.set(asset.Tag.ALIAS, stringToBytes(ASSET_TOKEN_ALIAS));
      query.set(asset.Tag.RETURN_TYPE, asset.ReturnType.ALL);
      const list = await asset.query(query);
      if (list.length === 0) {
        return null;
      }
      const secret = list[0].get(asset.Tag.SECRET) as Uint8Array | undefined;
      if (!secret) {
        return null;
      }
      return bytesToString(secret);
    } catch {
      return null;
    }
  }

  private async writeAssetSecret(serialized: string): Promise<boolean> {
    try {
      await this.deleteAssetSecret();
      const attr: asset.AssetMap = new Map();
      attr.set(asset.Tag.ALIAS, stringToBytes(ASSET_TOKEN_ALIAS));
      attr.set(asset.Tag.SECRET, stringToBytes(serialized));
      attr.set(asset.Tag.ACCESSIBILITY, asset.Accessibility.DEVICE_FIRST_UNLOCKED);
      attr.set(asset.Tag.IS_PERSISTENT, true);
      await asset.add(attr);
      return true;
    } catch {
      return false;
    }
  }

  private async deleteAssetSecret(): Promise<void> {
    try {
      const query: asset.AssetMap = new Map();
      query.set(asset.Tag.ALIAS, stringToBytes(ASSET_TOKEN_ALIAS));
      await asset.remove(query);
    } catch {
      // Ignore if not found or unavailable
    }
  }
}
