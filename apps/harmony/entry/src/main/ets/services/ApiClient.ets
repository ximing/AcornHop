import { http } from '@kit.NetworkKit';
import { rcp } from '@kit.RemoteCommunicationKit';
import { fileIo } from '@kit.CoreFileKit';

interface ApiEnvelope<T> {
  success: boolean;
  data?: T;
  error?: string;
  message?: string;
}

interface JsonRequestHeaders {
  'Content-Type': string;
  Accept: string;
  Authorization?: string;
}

interface BinaryRequestHeaders {
  'Content-Type': string;
}

interface RawHttpResult {
  statusCode: number;
  bodyText: string;
}

export interface BinaryPutResult {
  statusCode: number;
  etag: string;
}

export interface ApiClientHooks {
  getServerUrl: () => string;
  getAccessToken: () => string | null;
  refreshToken: () => Promise<boolean>;
  onUnauthorized: () => void;
}

type HttpVerb = 'GET' | 'POST' | 'PATCH' | 'DELETE';

export class ApiClient {
  private hooks: ApiClientHooks;
  private refreshInFlight: Promise<boolean> | null = null;

  constructor(hooks: ApiClientHooks) {
    this.hooks = hooks;
  }

  private async singleFlightRefresh(): Promise<boolean> {
    if (this.refreshInFlight) {
      return this.refreshInFlight;
    }
    this.refreshInFlight = this.hooks
      .refreshToken()
      .catch(() => false)
      .finally(() => {
        this.refreshInFlight = null;
      });
    return this.refreshInFlight;
  }

  private buildJsonHeaders(includeAuth: boolean): JsonRequestHeaders {
    const headers: JsonRequestHeaders = {
      'Content-Type': 'application/json',
      Accept: 'application/json',
    };
    if (includeAuth) {
      const token = this.hooks.getAccessToken();
      if (token) {
        headers.Authorization = `Bearer ${token}`;
      }
    }
    return headers;
  }

  private buildRcpHeaders(includeAuth: boolean): rcp.RequestHeaders {
    const headers: rcp.RequestHeaders = {
      'content-type': 'application/json',
      'accept': 'application/json',
    };
    if (includeAuth) {
      const token = this.hooks.getAccessToken();
      if (token) {
        headers['authorization'] = `Bearer ${token}`;
      }
    }
    return headers;
  }

  async requestRaw<T>(
    verb: HttpVerb,
    path: string,
    body?: Object,
    includeAuth: boolean = true,
    overrideBaseUrl?: string
  ): Promise<T> {
    const base = overrideBaseUrl ? overrideBaseUrl : this.hooks.getServerUrl();
    const url = `${base}${path}`;

    let response = await this.executeJsonRequest(url, verb, body, includeAuth);

    if (
      response.statusCode === 401 &&
      includeAuth &&
      !path.includes('/auth/refresh') &&
      !path.includes('/auth/login')
    ) {
      const refreshed = await this.singleFlightRefresh();
      if (refreshed) {
        response = await this.executeJsonRequest(url, verb, body, includeAuth);
      } else {
        this.hooks.onUnauthorized();
        throw new Error('Unauthorized');
      }
    }

    const rawText = response.bodyText;
    let parsed: ApiEnvelope<T> | null = null;
    if (rawText.length > 0) {
      try {
        parsed = JSON.parse(rawText) as ApiEnvelope<T>;
      } catch {
        parsed = null;
      }
    }

    if (response.statusCode < 200 || response.statusCode >= 300) {
      if (response.statusCode === 401 && includeAuth) {
        this.hooks.onUnauthorized();
      }
      const errMsg =
        parsed?.error ||
        parsed?.message ||
        (typeof parsed?.data === 'string' ? (parsed.data as string) : '') ||
        `HTTP ${response.statusCode}`;
      throw new Error(errMsg);
    }

    if (!parsed || !parsed.success) {
      const errMsg =
        parsed?.error ||
        parsed?.message ||
        (typeof parsed?.data === 'string' ? (parsed.data as string) : '') ||
        'Request failed';
      throw new Error(errMsg);
    }

    return parsed.data as T;
  }

  private async executeJsonRequest(
    url: string,
    verb: HttpVerb,
    body?: Object,
    includeAuth: boolean = true
  ): Promise<RawHttpResult> {
    // Use RemoteCommunicationKit (rcp) for PATCH because @ohos.net.http RequestMethod omits PATCH
    if (verb === 'PATCH') {
      const session = rcp.createSession();
      try {
        const serialized = body !== undefined ? JSON.stringify(body) : undefined;
        const req = new rcp.Request(
          url,
          'PATCH',
          this.buildRcpHeaders(includeAuth),
          serialized
        );
        const res = await session.fetch(req);
        const text = res.toString();
        return {
          statusCode: res.statusCode,
          bodyText: text !== null ? text : '',
        };
      } finally {
        session.close();
      }
    }

    const client = http.createHttp();
    try {
      let method: http.RequestMethod = http.RequestMethod.GET;
      if (verb === 'POST') {
        method = http.RequestMethod.POST;
      } else if (verb === 'DELETE') {
        method = http.RequestMethod.DELETE;
      }
      const options: http.HttpRequestOptions = {
        method,
        header: this.buildJsonHeaders(includeAuth),
        extraData: body !== undefined ? JSON.stringify(body) : undefined,
        expectDataType: http.HttpDataType.STRING,
        connectTimeout: 15000,
        readTimeout: 30000,
      };
      const res = await client.request(url, options);
      return {
        statusCode: res.responseCode,
        bodyText: typeof res.result === 'string' ? res.result : '',
      };
    } finally {
      client.destroy();
    }
  }

  async get<T>(path: string): Promise<T> {
    return this.requestRaw<T>('GET', path, undefined, true);
  }

  async getPlain<T>(path: string, overrideBaseUrl?: string): Promise<T | null> {
    const base = overrideBaseUrl ? overrideBaseUrl : this.hooks.getServerUrl();
    try {
      const response = await this.executeJsonRequest(`${base}${path}`, 'GET', undefined, false);
      if (response.statusCode < 200 || response.statusCode >= 300 || response.bodyText.length === 0) {
        return null;
      }
      return JSON.parse(response.bodyText) as T;
    } catch {
      return null;
    }
  }

  async post<T>(
    path: string,
    body?: Object,
    includeAuth: boolean = true,
    overrideBaseUrl?: string
  ): Promise<T> {
    return this.requestRaw<T>('POST', path, body, includeAuth, overrideBaseUrl);
  }

  async patch<T>(path: string, body?: Object): Promise<T> {
    return this.requestRaw<T>('PATCH', path, body, true);
  }

  async del<T>(path: string): Promise<T> {
    return this.requestRaw<T>('DELETE', path, undefined, true);
  }

  async putBinary(
    url: string,
    data: ArrayBuffer,
    contentType: string,
    registerAbort?: (abortFn: () => void) => void
  ): Promise<BinaryPutResult> {
    const client = http.createHttp();
    if (registerAbort) {
      registerAbort(() => {
        try {
          client.destroy();
        } catch {
          // ignore
        }
      });
    }
    try {
      const headers: BinaryRequestHeaders = {
        'Content-Type': contentType || 'application/octet-stream',
      };
      const options: http.HttpRequestOptions = {
        method: http.RequestMethod.PUT,
        header: headers,
        extraData: data,
        expectDataType: http.HttpDataType.STRING,
        connectTimeout: 20000,
        readTimeout: 60000,
      };
      const res = await client.request(url, options);
      const etag = this.extractHeader(res.header, 'etag') || 'etag';
      return {
        statusCode: res.responseCode,
        etag: etag.replace(/^"+|"+$/g, ''),
      };
    } finally {
      client.destroy();
    }
  }

  private extractHeader(headerObj: Object | undefined, targetKey: string): string | null {
    if (!headerObj) {
      return null;
    }
    const lowerTarget = targetKey.toLowerCase();
    const record = headerObj as Record<string, Object>;
    const keys = Object.keys(record);
    for (let i = 0; i < keys.length; i++) {
      if (keys[i].toLowerCase() === lowerTarget) {
        const val = record[keys[i]];
        if (typeof val === 'string') {
          return val;
        }
        if (Array.isArray(val) && val.length > 0 && typeof val[0] === 'string') {
          return val[0] as string;
        }
      }
    }
    return null;
  }

  async downloadToFile(
    url: string,
    destPath: string,
    onProgress?: (percent: number) => void
  ): Promise<void> {
    const client = http.createHttp();
    let fd: fileIo.File | null = null;
    try {
      fd = fileIo.openSync(
        destPath,
        fileIo.OpenMode.CREATE | fileIo.OpenMode.TRUNC | fileIo.OpenMode.READ_WRITE
      );
      let writeErrorMessage = '';
      client.on('dataReceive', (chunk: ArrayBuffer) => {
        if (writeErrorMessage.length > 0 || !fd) {
          return;
        }
        try {
          fileIo.writeSync(fd.fd, chunk);
        } catch (err) {
          writeErrorMessage = err instanceof Error ? err.message : 'Failed to write file';
        }
      });
      client.on('dataReceiveProgress', (info: http.DataReceiveProgressInfo) => {
        if (onProgress && info.totalSize > 0) {
          const pct = Math.min(99, Math.round((info.receiveSize / info.totalSize) * 100));
          onProgress(pct);
        }
      });
      const options: http.HttpRequestOptions = {
        method: http.RequestMethod.GET,
        connectTimeout: 20000,
        readTimeout: 120000,
      };
      const statusCode = await client.requestInStream(url, options);
      if (writeErrorMessage.length > 0) {
        throw new Error(writeErrorMessage);
      }
      if (statusCode < 200 || statusCode >= 300) {
        throw new Error(`Download failed: HTTP ${statusCode}`);
      }
      if (onProgress) {
        onProgress(100);
      }
    } finally {
      if (fd) {
        try {
          fileIo.closeSync(fd.fd);
        } catch {
          // ignore
        }
      }
      client.off('dataReceive');
      client.off('dataReceiveProgress');
      client.destroy();
    }
  }
}
