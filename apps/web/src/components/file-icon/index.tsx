import { useId, type ReactNode } from 'react';
import type { FileKind } from '../../lib/file-kind';

const colors = {
  red: ['#FF7957', '#E74C36'],
  blue: ['#55BFF2', '#3599F0'],
  green: ['#71DC67', '#4CAF42'],
  orange: ['#FA922C', '#F37216'],
  pink: ['#FF6D81', '#F03D68'],
  gray: ['#C0CBD4', '#99AEBB'],
  slate: ['#7299CE', '#38629E'],
  teal: ['#33C5C3', '#00899A'],
  purple: ['#B58AFF', '#7F4CE4'],
  gold: ['#F7B550', '#E38324'],
};

interface FileIconSpec {
  label: string;
  color: keyof typeof colors;
  mark: ReactNode;
  zipped?: boolean;
}

function stroke(d: string) {
  return (
    <path
      d={d}
      fill="none"
      stroke="white"
      strokeWidth="3"
      strokeLinecap="round"
      strokeLinejoin="round"
    />
  );
}

const icons: Record<FileKind, FileIconSpec> = {
  pdf: {
    label: 'PDF 文档',
    color: 'red',
    mark: (
      <path
        fill="none"
        stroke="white"
        strokeWidth="2"
        d="M17 36 26.25 21C29.5 15.5 18.5 15.5 21.75 21L31 36C34.2 41.2 39.5 32 33 32H15C8.5 32 13.8 41.2 17 36Z"
      />
    ),
  },
  document: { label: '文字文档', color: 'blue', mark: stroke('M13 20l5 17 6-16 6 16 5-17') },
  spreadsheet: { label: '电子表格', color: 'green', mark: stroke('M17 20l14 17m0-17L17 37') },
  presentation: {
    label: '演示文稿',
    color: 'orange',
    mark: stroke('M18 37V20h7.5a5 5 0 0 1 0 10H18'),
  },
  image: {
    label: '图片',
    color: 'green',
    mark: <path d="M12 36l7-10 4 5 6-9 8 14ZM21 21a3 3 0 1 1-6 0 3 3 0 1 1 6 0" />,
  },
  video: {
    label: '视频',
    color: 'orange',
    mark: <path d="M17 20q0-3 2.6-1.5l15 8q2.5 1.5 0 3l-15 8Q17 39 17 36Z" />,
  },
  audio: {
    label: '音频',
    color: 'pink',
    mark: (
      <path d="M32 17q2-.5 2 1.5V32c0 5-8 6-8 1.5 0-2.5 2.5-4 5-4V23l-11 2.5V35c0 5-8 6-8 1.5 0-2.5 2.5-4 5-4v-11Q17 20 19 20Z" />
    ),
  },
  text: { label: '文本文件', color: 'blue', mark: 'TXT' },
  log: { label: '日志', color: 'gray', mark: 'LOG' },
  markdown: {
    label: 'Markdown 文档',
    color: 'slate',
    mark: (
      <path d="M11 35V21h3.5l4 6 4-6H26v14h-3.5v-8.3l-4 6-4-6V35zm20-14h3.5v8H38l-5.25 6L27.5 29H31z" />
    ),
  },
  html: { label: '网页', color: 'blue', mark: 'HTML' },
  xml: { label: 'XML 文件', color: 'gray', mark: 'XML' },
  code: { label: '代码', color: 'teal', mark: stroke('m18 22-6 6 6 6m12-12 6 6-6 6m-4-15-4 18') },
  design: {
    label: '设计稿',
    color: 'purple',
    mark: (
      <path
        fillRule="evenodd"
        d="M24 17c-7 0-12 5-12 11s5 11 11 11c2 0 3-1 3-3 0-1-1-2-1-3s1-2 2-2h4c3 0 5-2 5-5 0-5-5-9-12-9ZM16.8 30a2 2 0 1 1 0-4 2 2 0 1 1 0 4Zm3.5-5.5a2 2 0 1 1 0-4 2 2 0 1 1 0 4Zm6.4-1a2 2 0 1 1 0-4 2 2 0 1 1 0 4Zm4.6 4.5a2 2 0 1 1 0-4 2 2 0 1 1 0 4Z"
      />
    ),
  },
  ebook: {
    label: '电子书',
    color: 'gold',
    mark: <path d="M12 20c4-1 8-1 11 2v16c-3-3-7-3-11-2zm24 0c-4-1-8-1-11 2v16c3-3 7-3 11-2z" />,
  },
  package: {
    label: '安装包',
    color: 'green',
    mark: (
      <path
        fillRule="evenodd"
        d="M17 18h14q3 0 3 3v14q0 3-3 3H17q-3 0-3-3V21q0-3 3-3Zm1 3a6 6 0 0 0 12 0h-2a4 4 0 0 1-8 0Z"
      />
    ),
  },
  contact: {
    label: '联系人',
    color: 'green',
    mark: <path d="M29 23a5 5 0 1 1-10 0 5 5 0 1 1 10 0M14 37c0-10 20-10 20 0Z" />,
  },
  mail: { label: '邮件', color: 'blue', mark: <path d="M12 20h24l-12 9Zm0 3 12 9 12-9v13H12Z" /> },
  archive: { label: '压缩包', color: 'gray', mark: null, zipped: true },
  zip: { label: 'ZIP 压缩包', color: 'gray', mark: 'ZIP', zipped: true },
  rar: { label: 'RAR 压缩包', color: 'gray', mark: 'RAR', zipped: true },
  '7z': { label: '7Z 压缩包', color: 'gray', mark: '7Z', zipped: true },
  unknown: {
    label: '文件',
    color: 'gray',
    mark: (
      <path
        fillRule="evenodd"
        d="M24 18a10 10 0 1 0 0 20 10 10 0 1 0 0-20ZM20 25c0-5.4 8-5.4 8 0 0 3.4-3 3.4-3 5.6h-2c0-3.8 3-3.7 3-5.6a2 2 0 0 0-4 0ZM24 32a1.25 1.25 0 1 1 0 2.5 1.25 1.25 0 1 1 0-2.5Z"
      />
    ),
  },
};

interface FileIconProps {
  kind: FileKind;
  size?: number;
  className?: string;
}

export default function FileIcon({ kind, size = 40, className }: FileIconProps) {
  const id = useId();
  const { label, color, mark, zipped } = icons[kind];
  const [start, end] = colors[color];
  return (
    <svg
      role="img"
      aria-label={label}
      width={size}
      height={size}
      viewBox="0 0 48 48"
      className={className}
      fill="white"
    >
      <defs>
        <linearGradient id={id} x1="0" y1={zipped ? 1 : 0} x2="0" y2={zipped ? 0 : 1}>
          <stop stopColor={start} />
          <stop offset="1" stopColor={end} />
        </linearGradient>
      </defs>
      {zipped ? (
        <>
          <rect x="6" width="36" height="48" rx="4" fill={`url(#${id})`} />
          <path
            fillRule="evenodd"
            d="M20 0h8v2h-8zm0 4h8v2h-8zm0 4h8v2h-8zm0 4h8v8h-8zm2 4v2h4v-2z"
          />
        </>
      ) : (
        <>
          <path
            fill={`url(#${id})`}
            d="M10 0h18l14 14v30a4 4 0 0 1-4 4H10a4 4 0 0 1-4-4V4a4 4 0 0 1 4-4Z"
          />
          <path fill="black" opacity=".12" d="M28 0v10a4 4 0 0 0 4 4h10Z" />
        </>
      )}
      {typeof mark === 'string' ? (
        <text
          x="24"
          y={zipped ? 36 : 33}
          textAnchor="middle"
          fontFamily="Arial, sans-serif"
          fontSize={mark.length > 3 ? 10 : 12}
          fontWeight="bold"
        >
          {mark}
        </text>
      ) : (
        mark
      )}
    </svg>
  );
}
