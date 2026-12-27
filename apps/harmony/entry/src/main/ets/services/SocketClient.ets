import { webSocket } from '@kit.NetworkKit';
import { BusinessError } from '@kit.BasicServicesKit';
import { DeviceInfo, TransferSession } from '../model/Types';
import {
  buildSocketIoWebSocketUrl,
  decodeSocketPacket,
  encodeEnginePong,
  encodeSocketConnect,
  encodeSocketEvent,
} from '../model/SocketProtocol';

export interface SocketClientCallbacks {
  onConnectionChange: (connected: boolean) => void;
  onTransferNew: (session: TransferSession) => void;
  onTransferProgress: (sessionId: string, progress: number, speed: number) => void;
  onDeviceList: (devices: DeviceInfo[]) => void;
}

interface DeviceRegisterPayload {
  deviceId: string;
  deviceName: string;
  deviceType: string;
}

interface TransferNotifyPayload {
  sessionId: string;
  targetDeviceId?: string;
}

interface TransferCompletePayload {
  sessionId: string;
}

interface TransferNewEvent {
  session?: TransferSession;
}

interface TransferProgressEvent {
  sessionId?: string;
  progress?: number;
  speed?: number;
}

interface DeviceListEvent {
  devices?: DeviceInfo[];
}

export class SocketClient {
  private ws: webSocket.WebSocket | null = null;
  private callbacks: SocketClientCallbacks;
  private serverUrl: string = '';
  private token: string = '';
  private deviceId: string = '';
  private deviceName: string = 'HarmonyOS Device';
  private deviceType: string = 'harmony';
  private connected: boolean = false;
  private intentionalClose: boolean = false;
  private heartbeatTimer: number = -1;
  private reconnectTimer: number = -1;
  private reconnectAttempt: number = 0;

  constructor(callbacks: SocketClientCallbacks) {
    this.callbacks = callbacks;
  }

  isConnected(): boolean {
    return this.connected;
  }

  getDeviceId(): string {
    return this.deviceId;
  }

  connect(
    serverUrl: string,
    token: string,
    deviceId: string,
    deviceName: string,
    deviceType: string = 'harmony'
  ): void {
    this.disconnect();
    this.intentionalClose = false;
    this.serverUrl = serverUrl;
    this.token = token;
    this.deviceId = deviceId;
    this.deviceName = deviceName;
    this.deviceType = deviceType;
    this.reconnectAttempt = 0;
    this.openSocket();
  }

  updateTokenAndReconnect(token: string): void {
    if (!this.serverUrl || !this.deviceId) {
      return;
    }
    this.token = token;
    if (!this.intentionalClose) {
      this.closeCurrentSocket();
      this.openSocket();
    }
  }

  disconnect(): void {
    this.intentionalClose = true;
    this.clearTimers();
    this.closeCurrentSocket();
    this.setConnected(false);
  }

  emitTransferNotify(sessionId: string, targetDeviceId?: string): void {
    if (!this.connected) {
      return;
    }
    const payload: TransferNotifyPayload = {
      sessionId,
      targetDeviceId,
    };
    this.sendRaw(encodeSocketEvent('transfer:notify', payload));
  }

  emitTransferComplete(sessionId: string): void {
    if (!this.connected) {
      return;
    }
    const payload: TransferCompletePayload = { sessionId };
    this.sendRaw(encodeSocketEvent('transfer:complete', payload));
  }

  private setConnected(value: boolean): void {
    if (this.connected !== value) {
      this.connected = value;
      this.callbacks.onConnectionChange(value);
    }
  }

  private clearTimers(): void {
    if (this.heartbeatTimer !== -1) {
      clearInterval(this.heartbeatTimer);
      this.heartbeatTimer = -1;
    }
    if (this.reconnectTimer !== -1) {
      clearTimeout(this.reconnectTimer);
      this.reconnectTimer = -1;
    }
  }

  private closeCurrentSocket(): void {
    const existing = this.ws;
    this.ws = null;
    if (existing) {
      try {
        existing.close();
      } catch {
        // ignore
      }
    }
  }

  private openSocket(): void {
    if (this.intentionalClose || !this.serverUrl || !this.token) {
      return;
    }
    const wsUrl = buildSocketIoWebSocketUrl(this.serverUrl);
    const socket = webSocket.createWebSocket();
    this.ws = socket;

    socket.on('open', () => {
      // Wait for Engine.IO open packet ("0{...}") before sending Socket.IO connect
    });

    socket.on('message', (err: BusinessError, value: string | ArrayBuffer) => {
      if (err || typeof value !== 'string') {
        return;
      }
      this.handleRawMessage(value);
    });

    socket.on('close', () => {
      if (this.ws === socket) {
        this.ws = null;
        this.setConnected(false);
        this.stopHeartbeat();
        this.scheduleReconnect();
      }
    });

    socket.on('error', () => {
      if (this.ws === socket) {
        this.setConnected(false);
        this.stopHeartbeat();
        this.scheduleReconnect();
      }
    });

    socket.connect(wsUrl).catch(() => {
      if (this.ws === socket) {
        this.setConnected(false);
        this.scheduleReconnect();
      }
    });
  }

  private handleRawMessage(raw: string): void {
    const packet = decodeSocketPacket(raw);
    if (packet.kind === 'eio_open') {
      this.sendRaw(encodeSocketConnect(this.token));
      return;
    }
    if (packet.kind === 'eio_ping') {
      this.sendRaw(encodeEnginePong());
      return;
    }
    if (packet.kind === 'sio_connect') {
      this.reconnectAttempt = 0;
      this.setConnected(true);
      const registerPayload: DeviceRegisterPayload = {
        deviceId: this.deviceId,
        deviceName: this.deviceName,
        deviceType: this.deviceType,
      };
      this.sendRaw(encodeSocketEvent('device:register', registerPayload));
      this.startHeartbeat();
      return;
    }
    if (packet.kind === 'sio_disconnect' || packet.kind === 'eio_close') {
      this.setConnected(false);
      this.stopHeartbeat();
      this.scheduleReconnect();
      return;
    }
    if (packet.kind === 'sio_connect_error') {
      this.setConnected(false);
      this.stopHeartbeat();
      this.scheduleReconnect();
      return;
    }
    if (packet.kind === 'sio_event' && packet.eventName && packet.payloadJson) {
      this.handleEvent(packet.eventName, packet.payloadJson);
    }
  }

  private handleEvent(eventName: string, payloadJson: string): void {
    try {
      if (eventName === 'transfer:new') {
        const evt = JSON.parse(payloadJson) as TransferNewEvent;
        if (evt.session) {
          this.callbacks.onTransferNew(evt.session);
        }
        return;
      }
      if (eventName === 'transfer:progress') {
        const evt = JSON.parse(payloadJson) as TransferProgressEvent;
        if (evt.sessionId !== undefined) {
          this.callbacks.onTransferProgress(
            evt.sessionId,
            evt.progress ?? 0,
            evt.speed ?? 0
          );
        }
        return;
      }
      if (eventName === 'device:list') {
        const evt = JSON.parse(payloadJson) as DeviceListEvent;
        if (evt.devices) {
          this.callbacks.onDeviceList(evt.devices);
        }
      }
    } catch {
      // Ignore malformed event payloads
    }
  }

  private sendRaw(message: string): void {
    if (!this.ws) {
      return;
    }
    this.ws.send(message).catch(() => {
      // Socket drop will trigger reconnect
    });
  }

  private startHeartbeat(): void {
    this.stopHeartbeat();
    this.heartbeatTimer = setInterval(() => {
      if (this.connected && this.deviceId) {
        this.sendRaw(encodeSocketEvent('device:heartbeat'));
      }
    }, 30000);
  }

  private stopHeartbeat(): void {
    if (this.heartbeatTimer !== -1) {
      clearInterval(this.heartbeatTimer);
      this.heartbeatTimer = -1;
    }
  }

  private scheduleReconnect(): void {
    if (this.intentionalClose || this.reconnectTimer !== -1) {
      return;
    }
    const delayMs = Math.min(30000, 1500 * Math.pow(2, Math.min(this.reconnectAttempt, 4)));
    this.reconnectAttempt += 1;
    this.reconnectTimer = setTimeout(() => {
      this.reconnectTimer = -1;
      if (!this.intentionalClose && !this.connected) {
        this.closeCurrentSocket();
        this.openSocket();
      }
    }, delayMs);
  }
}
