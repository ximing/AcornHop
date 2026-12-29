// Match the HarmonyOS file categories without changing the MIME type used for transfers.
const aliases = {
  image: 'jpg jpeg png gif webp bmp svg heic heif avif tif tiff ico',
  video: 'mp4 m4v mov webm mkv avi flv wmv mpg mpeg 3gp',
  audio: 'mp3 m4a aac wav ogg opus flac amr wma ape aiff',
  pdf: 'pdf application/pdf',
  document:
    'doc docx docm odt rtf wps pages application/msword application/rtf application/vnd.openxmlformats-officedocument.wordprocessingml.document application/vnd.oasis.opendocument.text',
  spreadsheet:
    'xls xlsx xlsm xlsb csv tsv ods et numbers text/csv text/tab-separated-values application/vnd.ms-excel application/vnd.openxmlformats-officedocument.spreadsheetml.sheet application/vnd.oasis.opendocument.spreadsheet',
  presentation:
    'ppt pptx pptm pps ppsx odp dps key application/vnd.ms-powerpoint application/vnd.openxmlformats-officedocument.presentationml.presentation application/vnd.oasis.opendocument.presentation',
  text: 'txt',
  log: 'log',
  markdown: 'md markdown mdx text/markdown',
  html: 'htm html text/html',
  xml: 'xml application/xml text/xml',
  code: 'json json5 yaml yml toml ini js jsx mjs cjs ts tsx ets css scss vue py go rs java kt swift c cpp h hpp cs rb php sh sql application/json application/javascript text/javascript text/css application/yaml',
  zip: 'zip application/zip application/x-zip-compressed',
  rar: 'rar application/vnd.rar application/x-rar-compressed',
  '7z': '7z application/x-7z-compressed',
  archive: 'tar gz tgz bz2 xz zst application/gzip application/x-tar application/x-gzip',
  package:
    'hap hsp app apk apks aab ipa dmg pkg exe msi deb rpm application/vnd.android.package-archive application/vnd.huawei.hap',
  design: 'fig sketch psd ai xd indd eps',
  ebook: 'epub mobi azw azw3 fb2 application/epub+zip application/x-mobipocket-ebook',
  contact: 'vcf text/vcard text/x-vcard',
  mail: 'eml msg message/rfc822',
};

export type FileKind = keyof typeof aliases | 'unknown';

const kinds = new Map<string, FileKind>();
for (const kind of Object.keys(aliases) as (keyof typeof aliases)[]) {
  for (const alias of aliases[kind].split(' ')) kinds.set(alias, kind);
}

function kindForMime(mimeType?: string | null): FileKind | undefined {
  const mime = mimeType?.split(';', 1)[0].trim().toLowerCase();
  if (!mime) return;
  if (mime.startsWith('image/')) return 'image';
  if (mime.startsWith('video/')) return 'video';
  if (mime.startsWith('audio/')) return 'audio';
  return kinds.get(mime) ?? (mime.startsWith('text/') ? 'text' : undefined);
}

export function fileKind(
  name: string,
  mimeType?: string | null,
  contentType?: string | null
): FileKind {
  // A .hap may arrive as application/zip, or Markdown as text/plain.
  const dot = name.lastIndexOf('.');
  const extension = dot > 0 ? name.slice(dot + 1) : '';
  const byName = kinds.get(extension.trim().toLowerCase());
  return byName ?? kindForMime(mimeType) ?? kindForMime(contentType) ?? 'unknown';
}

// Small text files share the inline message format. Web sends messages as
// text.txt, and the server assigns untitled when a client omits the name.
export function hasTextFileName(name?: string | null): boolean {
  return !!name && name !== 'text.txt' && name !== 'untitled';
}
