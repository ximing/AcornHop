import { Laptop, Smartphone, Globe, Monitor } from 'lucide-react';

export default function DeviceIcon({ type, size = 16 }: { type?: string; size?: number }) {
  const Icon =
    type === 'web'
      ? Globe
      : type === 'desktop'
        ? Laptop
        : type === 'android' || type === 'ios' || type === 'harmony' || type === 'harmonyos'
          ? Smartphone
          : Monitor;
  return <Icon size={size} aria-hidden="true" />;
}
