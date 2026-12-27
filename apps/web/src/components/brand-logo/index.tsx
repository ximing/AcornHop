interface BrandLogoProps {
  size?: number;
  className?: string;
}

export default function BrandLogo({ size = 32, className }: BrandLogoProps) {
  return (
    <svg
      aria-hidden="true"
      className={className}
      focusable="false"
      height={size}
      viewBox="0 0 1024 1024"
      width={size}
    >
      <rect x="32" y="32" width="960" height="960" rx="224" fill="#8D9C80" />
      <g fill="none" stroke="#F7F5F2" strokeLinecap="round" opacity="0.42">
        <ellipse cx="512" cy="712" rx="336" ry="126" strokeWidth="26" />
        <ellipse cx="512" cy="706" rx="218" ry="80" strokeWidth="22" />
      </g>
      <polygon points="212,434 812,232 454,536" fill="#F7F5F2" />
      <polygon points="812,232 528,582 632,684" fill="#F7F5F2" />
      <polygon points="812,232 454,536 476,684 528,582" fill="#DFC8A2" />
      <polygon points="476,684 568,616 528,582" fill="#C7AE85" />
    </svg>
  );
}
