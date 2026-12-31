import { cryptoFramework } from '@kit.CryptoArchitectureKit';
import { util } from '@kit.ArkTS';

export const OIDC_CALLBACK_PREFIX: string = 'zensend://auth/callback?';

export interface OidcAttempt {
  server: string;
  state: string;
  verifier: string;
  started: number;
}

export interface OidcCallback {
  state: string;
  code: string;
  error: string;
}

export interface OidcStatus {
  enabled: boolean;
}



function base64Url(data: Uint8Array): string {
  return new util.Base64Helper()
    .encodeToStringSync(data)
    .replace(/\+/g, '-')
    .replace(/\//g, '_')
    .replace(/=+$/, '');
}

export function randomToken(): string {
  const bytes = cryptoFramework.createRandom().generateRandomSync(32).data;
  return base64Url(bytes);
}

export function codeChallenge(verifier: string): string {
  const md = cryptoFramework.createMd('SHA256');
  md.updateSync({ data: new util.TextEncoder().encodeInto(verifier) });
  return base64Url(md.digestSync().data);
}

export function createAttempt(server: string, now: number): OidcAttempt {
  const verifier = randomToken();
  return {
    server: server,
    state: randomToken(),
    verifier: verifier,
    started: now,
  };
}

export function startUrl(attempt: OidcAttempt): string {
  return attempt.server +
    '/api/auth/oidc/start?client=mobile' +
    '&state=' + encodeURIComponent(attempt.state) +
    '&challenge=' + encodeURIComponent(codeChallenge(attempt.verifier));
}

export function parseCallback(uri: string): OidcCallback | null {
  if (!uri.startsWith(OIDC_CALLBACK_PREFIX) || uri.indexOf('#') >= 0) {
    return null;
  }
  const query = uri.substring(OIDC_CALLBACK_PREFIX.length);
  let state = '';
  let code = '';
  let error = '';
  const parts = query.split('&');
  for (let i = 0; i < parts.length; i++) {
    const part = parts[i];
    const eq = part.indexOf('=');
    if (eq <= 0) {
      continue;
    }
    const key = decodeURIComponent(part.substring(0, eq));
    const value = decodeURIComponent(part.substring(eq + 1).replace(/\+/g, ' '));
    if (key === 'state') {
      state = value;
    } else if (key === 'code') {
      code = value;
    } else if (key === 'error') {
      error = value;
    }
  }
  if (state.length === 0) {
    return null;
  }
  return { state: state, code: code, error: error };
}

export function oidcErrorText(code: string): string {
  if (code === 'OIDC_STATE') return '登录已失效，请重新发起';
  if (code === 'OIDC_DENIED') return '统一账号登录被拒绝。若账号已停用，请联系管理员';
  if (code === 'OIDC_UNAVAILABLE') return '暂时无法连接统一账号服务，请稍后再试';
  if (code === 'OIDC_SUBJECT') return '统一账号没有返回用户标识，请联系管理员检查 basic scope';
  if (code === 'OIDC_AUDIENCE') return '统一账号令牌不能用于本系统，请联系管理员检查受众';
  if (code === 'OIDC_EMAIL_CONFLICT') return '该邮箱已有搬栗鼠账号，请先用邮箱密码登录或在网页端绑定';
  if (code === 'OIDC_EMAIL_INVALID') return '统一账号的邮箱无法使用，请联系管理员';
  if (code === 'OIDC_IDENTITY_TAKEN') return '这个统一账号已经绑定了另一个用户';
  if (code === 'OIDC_IDENTITY_EXISTS') return '当前用户已经绑定了另一个统一账号';
  if (code === 'OIDC_BIND_SESSION') return '绑定需要保持登录，请重新登录后再试';
  if (code === 'RATE_LIMITED') return '请求过于频繁，请稍后再试';
  return '统一账号登录没有完成';
}
