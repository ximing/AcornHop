import { TransferSession } from './Types';

export type FileKind = 'image' | 'video' | 'audio' | 'pdf' | 'document' | 'spreadsheet' |
  'presentation' | 'text' | 'log' | 'markdown' | 'code' | 'html' | 'xml' | 'archive' |
  'zip' | 'rar' | '7z' | 'package' | 'design' | 'ebook' | 'contact' | 'mail' | 'unknown';

// These aliases only affect presentation. Uploads and system file handlers keep the original MIME type.
const kinds = new Map<string, FileKind>();

function register(kind: FileKind, aliases: string[]): void {
  for (const alias of aliases) {
    kinds.set(alias, kind);
  }
}

register('image', ['jpg', 'jpeg', 'png', 'gif', 'webp', 'bmp', 'svg', 'heic', 'heif', 'avif', 'tif', 'tiff', 'ico']);
register('video', ['mp4', 'm4v', 'mov', 'webm', 'mkv', 'avi', 'flv', 'wmv', 'mpg', 'mpeg', '3gp']);
register('audio', ['mp3', 'm4a', 'aac', 'wav', 'ogg', 'opus', 'flac', 'amr', 'wma', 'ape', 'aiff']);
register('pdf', ['pdf', 'application/pdf']);
register('document', [
  'doc', 'docx', 'docm', 'odt', 'rtf', 'wps', 'pages', 'application/msword', 'application/rtf',
  'application/vnd.openxmlformats-officedocument.wordprocessingml.document', 'application/vnd.oasis.opendocument.text',
]);
register('spreadsheet', [
  'xls', 'xlsx', 'xlsm', 'xlsb', 'csv', 'tsv', 'ods', 'et', 'numbers', 'text/csv', 'text/tab-separated-values',
  'application/vnd.ms-excel', 'application/vnd.openxmlformats-officedocument.spreadsheetml.sheet',
  'application/vnd.oasis.opendocument.spreadsheet',
]);
register('presentation', [
  'ppt', 'pptx', 'pptm', 'pps', 'ppsx', 'odp', 'dps', 'key', 'application/vnd.ms-powerpoint',
  'application/vnd.openxmlformats-officedocument.presentationml.presentation', 'application/vnd.oasis.opendocument.presentation',
]);
register('text', ['txt']);
register('log', ['log']);
register('markdown', ['md', 'markdown', 'mdx', 'text/markdown']);
register('html', ['htm', 'html', 'text/html']);
register('xml', ['xml', 'application/xml', 'text/xml']);
register('code', [
  'json', 'json5', 'yaml', 'yml', 'toml', 'ini', 'js', 'jsx', 'mjs', 'cjs', 'ts', 'tsx', 'ets', 'css', 'scss',
  'vue', 'py', 'go', 'rs', 'java', 'kt', 'swift', 'c', 'cpp', 'h', 'hpp', 'cs', 'rb', 'php', 'sh', 'sql',
  'application/json', 'application/javascript', 'text/javascript', 'text/css', 'application/yaml',
]);
register('zip', ['zip', 'application/zip', 'application/x-zip-compressed']);
register('rar', ['rar', 'application/vnd.rar', 'application/x-rar-compressed']);
register('7z', ['7z', 'application/x-7z-compressed']);
register('archive', ['tar', 'gz', 'tgz', 'bz2', 'xz', 'zst', 'application/gzip', 'application/x-tar', 'application/x-gzip']);
register('package', [
  'hap', 'hsp', 'app', 'apk', 'apks', 'aab', 'ipa', 'dmg', 'pkg', 'exe', 'msi', 'deb', 'rpm',
  'application/vnd.android.package-archive', 'application/vnd.huawei.hap',
]);
register('design', ['fig', 'sketch', 'psd', 'ai', 'xd', 'indd', 'eps']);
register('ebook', ['epub', 'mobi', 'azw', 'azw3', 'fb2', 'application/epub+zip', 'application/x-mobipocket-ebook']);
register('contact', ['vcf', 'text/vcard', 'text/x-vcard']);
register('mail', ['eml', 'msg', 'message/rfc822']);

export function fileKindForName(name: string): FileKind {
  const dot = name.lastIndexOf('.');
  return dot > 0 ? kinds.get(name.slice(dot + 1).trim().toLowerCase()) ?? 'unknown' : 'unknown';
}

function kindForMime(mimeType?: string | null): FileKind | undefined {
  const mime = (mimeType || '').split(';')[0].trim().toLowerCase();
  if (mime.startsWith('image/')) return 'image';
  if (mime.startsWith('video/')) return 'video';
  if (mime.startsWith('audio/')) return 'audio';
  return kinds.get(mime) ?? (mime.startsWith('text/') ? 'text' : undefined);
}

export function transferFileKind(transfer: TransferSession): FileKind {
  const item = transfer.items?.[0];
  // Preserve specific extensions such as .md, .hap and .docx even when sent as plain text or ZIP.
  const byName = fileKindForName(item?.name || transfer.originalFileName || '');
  if (byName !== 'unknown') {
    return byName;
  }
  return kindForMime(item?.mimeType) ?? kindForMime(transfer.contentType) ?? 'unknown';
}
