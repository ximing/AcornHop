interface BrandLogoProps {
  size?: number;
  className?: string;
}

export default function BrandLogo({ size = 32, className }: BrandLogoProps) {
  return <img src="/favicon.svg" alt="" width={size} height={size} className={className} />;
}
