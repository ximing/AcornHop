import { Service } from '@rabjs/react';
import { SocketService } from './socket.service';
import { ApiService } from './api.service';
import type { Device, DeviceListResponse } from '@zen-send/shared';

export class DeviceService extends Service {
  private _devices: Device[] = [];
  private _loading = false;
  private revision = 0;

  get devices() {
    return this._devices;
  }
  updateDevices(devices: Device[]) {
    // A socket update or logout supersedes any earlier HTTP request.
    this.revision++;
    this._loading = false;
    this._devices = devices;
  }

  get loading() {
    return this._loading;
  }

  get apiService() {
    return this.resolve(ApiService);
  }

  private get socket() {
    return this.resolve(SocketService);
  }

  get currentDeviceId(): string {
    return this.socket.getDeviceId();
  }

  isCurrentDevice(deviceId: string): boolean {
    return deviceId === this.currentDeviceId;
  }

  async loadDevices() {
    const revision = ++this.revision;
    this._loading = true;
    try {
      // Server returns { success: true, data: { devices: [...] } }
      const response = await this.apiService.get<DeviceListResponse>('/api/devices');
      if (revision === this.revision) this._devices = response.devices || [];
    } catch (error) {
      console.error('Failed to load devices:', error);
    } finally {
      if (revision === this.revision) this._loading = false;
    }
  }

  async removeDevice(deviceId: string) {
    try {
      await this.apiService.delete(`/api/devices/${deviceId}`);
      this.updateDevices(this._devices.filter((d) => d.id !== deviceId));
    } catch (error) {
      console.error('Failed to remove device:', error);
      throw error;
    }
  }
}
