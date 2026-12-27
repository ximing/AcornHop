import { AuthTokens, QrLoginResult } from './Types';

interface ParsedQrUser {
  id?: string;
  email?: string;
  nickname?: string;
  avatarUrl?: string;
}

interface ParsedQrTokens {
  accessToken?: string;
  refreshToken?: string;
  user?: ParsedQrUser;
}

function extractQueryParam(rawUrl: string, key: string): string | null {
  const qIdx = rawUrl.indexOf('?');
  if (qIdx < 0) {
    return null;
  }
  let query = rawUrl.slice(qIdx + 1);
  const hashIdx = query.indexOf('#');
  if (hashIdx >= 0) {
    query = query.slice(0, hashIdx);
  }
  const pairs = query.split('&');
  for (let i = 0; i < pairs.length; i++) {
    const pair = pairs[i];
    const eqIdx = pair.indexOf('=');
    const k = eqIdx >= 0 ? pair.slice(0, eqIdx) : pair;
    if (k === key) {
      return eqIdx >= 0 ? pair.slice(eqIdx + 1) : '';
    }
  }
  return null;
}

function extractOrigin(rawUrl: string): string | null {
  const schemeEnd = rawUrl.indexOf('://');
  if (schemeEnd <= 0) {
    return null;
  }
  const scheme = rawUrl.slice(0, schemeEnd).toLowerCase();
  if (scheme !== 'http' && scheme !== 'https') {
    return null;
  }
  const hostStart = schemeEnd + 3;
  let hostEnd = rawUrl.length;
  for (let i = hostStart; i < rawUrl.length; i++) {
    const ch = rawUrl.charAt(i);
    if (ch === '/' || ch === '?' || ch === '#') {
      hostEnd = i;
      break;
    }
  }
  const host = rawUrl.slice(hostStart, hostEnd);
  if (!host) {
    return null;
  }
  return `${scheme}://${host}`;
}

export function parseQrLoginData(raw: string): QrLoginResult | null {
  const trimmed = raw.trim();
  if (!trimmed) {
    return null;
  }
  const serverUrl = extractOrigin(trimmed);
  const dataParam = extractQueryParam(trimmed, 'data');
  if (!serverUrl || !dataParam) {
    return null;
  }
  try {
    let decoded = decodeURIComponent(dataParam);
    // Support double-encoded query payloads as well as single-encoded
    if (decoded.startsWith('%7B') || decoded.startsWith('%7b')) {
      decoded = decodeURIComponent(decoded);
    }
    const parsed = JSON.parse(decoded) as ParsedQrTokens;
    if (
      !parsed ||
      typeof parsed.accessToken !== 'string' ||
      !parsed.accessToken ||
      typeof parsed.refreshToken !== 'string' ||
      !parsed.refreshToken ||
      !parsed.user ||
      typeof parsed.user.id !== 'string' ||
      !parsed.user.id ||
      typeof parsed.user.email !== 'string' ||
      !parsed.user.email
    ) {
      return null;
    }
    const tokens: AuthTokens = {
      accessToken: parsed.accessToken,
      refreshToken: parsed.refreshToken,
      user: {
        id: parsed.user.id,
        email: parsed.user.email,
        nickname: parsed.user.nickname,
        avatarUrl: parsed.user.avatarUrl,
      },
    };
    return { tokens, serverUrl };
  } catch {
    return null;
  }
}
