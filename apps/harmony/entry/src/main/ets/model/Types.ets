export type TransferFilter = 'all' | 'file' | 'text';
export type TimeFilter = 'all' | 'today' | 'week' | 'month';
export type ThemeMode = 'light' | 'dark';
export type ThemePreference = 'system' | 'light' | 'dark';
export type AppSection = 'transfers' | 'notes' | 'downloads' | 'search' | 'settings';
export type UploadStatus = 'uploading' | 'completed' | 'failed' | 'cancelled';
export type DownloadStatus = 'downloading' | 'completed' | 'failed';

export interface AuthUser {
  id: string;
  email: string;
  nickname?: string;
  avatarUrl?: string;
}

export interface AuthTokens {
  accessToken: string;
  refreshToken: string;
  user: AuthUser;
}

export interface UserProfile {
  id: string;
  email: string;
  nickname?: string;
  avatarUrl?: string;
}

export interface DeviceInfo {
  id: string;
  name: string;
  type: string;
  lastSeen?: number;
  isOnline: boolean;
}

export interface TransferItem {
  id: string;
  sessionId: string;
  type: 'file' | 'text';
  name: string | null;
  mimeType: string | null;
  size: number;
  content?: string;
  thumbnailKey?: string;
  storageType: 'db' | 's3';
  createdAt: number;
}

export interface TransferSession {
  id: string;
  userId: string;
  sourceDeviceId: string;
  targetDeviceId: string | null;
  status: string;
  s3Bucket: string;
  s3Key: string;
  originalFileName: string;
  totalSize: number;
  chunkCount: number;
  receivedChunks: number;
  contentType: string;
  ttlExpiresAt: number;
  createdAt: number;
  completedAt?: number;
  items?: TransferItem[];
}

export interface TransferListResult {
  transfers: TransferSession[];
  hasMore: boolean;
}

export interface InitTransferResult {
  sessionId: string;
  storageType?: string;
  s3Bucket?: string;
  s3Key?: string;
  chunkCount?: number;
  chunkSize?: number;
  presignedUrls?: string[];
}

export interface ExternalLinkResult {
  url: string;
  expiresAt: number;
}

export interface DownloadUrlResult {
  downloadUrl: string;
}

export interface AvatarPresignResult {
  uploadUrl: string;
  key: string;
}

export interface UploadProgress {
  sessionId: string;
  serverSessionId?: string;
  fileName: string;
  progress: number;
  speed: number;
  eta: number;
  status: UploadStatus;
}

export interface DownloadProgress {
  sessionId: string;
  transfer: TransferSession;
  progress: number;
  status: DownloadStatus;
  localPath?: string;
  localUri?: string;
}

export interface NoteListItem {
  id: string;
  title: string;
  sortOrder: number;
  updatedAt: number;
}

export interface NoteSearchMatch {
  start: number;
  end: number;
  snippet: string;
}

export interface NoteSearchHit {
  id: string;
  title: string;
  updatedAt: number;
  titleMatch: boolean;
  matches: NoteSearchMatch[];
}

export interface NoteDetail {
  id: string;
  userId: string;
  title: string;
  content: string;
  sortOrder: number;
  createdAt: number;
  updatedAt: number;
  isShared?: boolean;
  shareToken?: string;
}

export interface PickedFile {
  uri: string;
  name: string;
  mimeType: string;
  size?: number;
}

export interface IncomingSharePayload {
  text?: string;
  files: PickedFile[];
}

export interface QrLoginResult {
  tokens: AuthTokens;
  serverUrl: string;
}
