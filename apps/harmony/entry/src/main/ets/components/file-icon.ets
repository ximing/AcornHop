import { FileKind } from '../model/file-kind';

interface FileIconInfo {
  image: Resource;
  label: string;
}

const ICONS: Record<string, FileIconInfo> = {
  'image': { image: $r('sys.media.ic_grid_image'), label: '图片' },
  'video': { image: $r('sys.media.ic_grid_video'), label: '视频' },
  'audio': { image: $r('sys.media.ic_grid_audio'), label: '音频' },
  'pdf': { image: $r('sys.media.ic_grid_pdf'), label: 'PDF 文档' },
  'document': { image: $r('sys.media.ic_grid_doc'), label: '文字文档' },
  'spreadsheet': { image: $r('sys.media.ic_grid_xls'), label: '电子表格' },
  'presentation': { image: $r('sys.media.ic_grid_pptx'), label: '演示文稿' },
  'text': { image: $r('sys.media.ic_grid_txt'), label: '文本文件' },
  'log': { image: $r('sys.media.ic_grid_log'), label: '日志' },
  'markdown': { image: $r('app.media.ic_file_markdown'), label: 'Markdown 文档' },
  'code': { image: $r('app.media.ic_file_code'), label: '代码' },
  'html': { image: $r('sys.media.ic_grid_html'), label: '网页' },
  'xml': { image: $r('sys.media.ic_grid_xml'), label: 'XML 文件' },
  'archive': { image: $r('sys.media.ic_normal_compress'), label: '压缩包' },
  'zip': { image: $r('sys.media.ic_grid_zip'), label: 'ZIP 压缩包' },
  'rar': { image: $r('sys.media.ic_grid_rar'), label: 'RAR 压缩包' },
  '7z': { image: $r('sys.media.ic_grid_7z'), label: '7Z 压缩包' },
  'package': { image: $r('sys.media.ic_grid_applications'), label: '安装包' },
  'design': { image: $r('app.media.ic_file_design'), label: '设计稿' },
  'ebook': { image: $r('app.media.ic_file_book'), label: '电子书' },
  'contact': { image: $r('sys.media.ic_grid_contacts'), label: '联系人' },
  'mail': { image: $r('sys.media.ic_grid_mail'), label: '邮件' },
  'unknown': { image: $r('sys.media.ic_grid_unknown'), label: '文件' },
};

interface FileIconOptions {
  kind: FileKind;
  iconSize: number;
}

@Builder
export function FileIcon($$: FileIconOptions) {
  Image(ICONS[$$.kind].image)
    .width($$.iconSize)
    .height($$.iconSize)
    .objectFit(ImageFit.Contain)
    .accessibilityText(ICONS[$$.kind].label)
}
