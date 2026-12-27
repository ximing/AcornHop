// Pure ArkTS Engine.IO v4 + Socket.IO v4 WebSocket protocol codec.
// Compatible with apps/server socket.io@^4.8.3.

import { toWebSocketUrl } from './Formatters';

export interface EngineOpenPayload {
  sid: string;
  pingInterval: number;
  pingTimeout: number;
  maxPayload?: number;
}

export type DecodedPacketKind =
  | 'eio_open'
  | 'eio_close'
  | 'eio_ping'
  | 'eio_pong'
  | 'sio_connect'
  | 'sio_disconnect'
  | 'sio_event'
  | 'sio_connect_error'
  | 'unknown';

export interface DecodedPacket {
  kind: DecodedPacketKind;
  open?: EngineOpenPayload;
  sid?: string;
  eventName?: string;
  payloadJson?: string;
  errorMessage?: string;
}

export function buildSocketIoWebSocketUrl(serverUrl: string): string {
  const wsBase = toWebSocketUrl(serverUrl);
  return `${wsBase}/socket.io/?EIO=4&transport=websocket`;
}

export function encodeEnginePong(): string {
  return '3';
}

interface SocketAuthPayload {
  token: string;
}

export function encodeSocketConnect(token: string): string {
  const authPayload: SocketAuthPayload = { token };
  const auth = JSON.stringify(authPayload);
  return `40${auth}`;
}

export function encodeSocketEvent(eventName: string, payload?: Object): string {
  if (payload === undefined) {
    return `42${JSON.stringify([eventName])}`;
  }
  return `42${JSON.stringify([eventName, payload])}`;
}

export function decodeSocketPacket(raw: string): DecodedPacket {
  if (!raw || raw.length === 0) {
    return { kind: 'unknown' };
  }
  const eioType = raw.charAt(0);
  if (eioType === '0') {
    try {
      const parsed = JSON.parse(raw.slice(1)) as EngineOpenPayload;
      return {
        kind: 'eio_open',
        open: {
          sid: parsed.sid || '',
          pingInterval: parsed.pingInterval > 0 ? parsed.pingInterval : 25000,
          pingTimeout: parsed.pingTimeout > 0 ? parsed.pingTimeout : 20000,
          maxPayload: parsed.maxPayload,
        },
      };
    } catch {
      return { kind: 'unknown' };
    }
  }
  if (eioType === '1') {
    return { kind: 'eio_close' };
  }
  if (eioType === '2') {
    return { kind: 'eio_ping' };
  }
  if (eioType === '3') {
    return { kind: 'eio_pong' };
  }
  if (eioType === '4') {
    if (raw.length < 2) {
      return { kind: 'unknown' };
    }
    const sioType = raw.charAt(1);
    const body = raw.slice(2);
    if (sioType === '0') {
      let sid = '';
      if (body.length > 0) {
        try {
          const obj = JSON.parse(body) as Record<string, string>;
          sid = obj['sid'] || '';
        } catch {
          sid = '';
        }
      }
      return { kind: 'sio_connect', sid };
    }
    if (sioType === '1') {
      return { kind: 'sio_disconnect' };
    }
    if (sioType === '2') {
      // Optional ack id before '['
      const arrayStart = body.indexOf('[');
      if (arrayStart < 0) {
        return { kind: 'unknown' };
      }
      try {
        const arr = JSON.parse(body.slice(arrayStart)) as Object[];
        if (!Array.isArray(arr) || arr.length === 0 || typeof arr[0] !== 'string') {
          return { kind: 'unknown' };
        }
        const eventName = arr[0] as string;
        const payloadJson = arr.length > 1 ? JSON.stringify(arr[1]) : undefined;
        return { kind: 'sio_event', eventName, payloadJson };
      } catch {
        return { kind: 'unknown' };
      }
    }
    if (sioType === '4') {
      let message = 'Socket authentication failed';
      if (body.length > 0) {
        try {
          const errObj = JSON.parse(body) as Record<string, string>;
          if (errObj['message']) {
            message = errObj['message'];
          }
        } catch {
          message = body;
        }
      }
      return { kind: 'sio_connect_error', errorMessage: message };
    }
  }
  return { kind: 'unknown' };
}
