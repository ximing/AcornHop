import { ThemeMode, ThemePreference } from '../model/Types';

export interface ThemePalette {
  bgPrimary: string;
  bgSurface: string;
  bgElevated: string;
  textPrimary: string;
  textSecondary: string;
  textMuted: string;
  borderDefault: string;
  borderSubtle: string;
  // Higher contrast variants for interactive controls and small metadata.
  action: string;
  onAction: string;
  secondaryLabel: string;
  segmentTrack: string;
  fileIcon: string;
  fileTile: string;
  accent: string;
  accentSoft: string;
  success: string;
  danger: string;
  overlay: string;
  onAccent: string;
}

export const LIGHT_PALETTE: ThemePalette = {
  bgPrimary: '#F7F5F2',
  action: '#306C56',
  onAction: '#FFFFFF',
  secondaryLabel: '#666B68',
  segmentTrack: '#EAEAE6',
  fileIcon: '#3166AD',
  fileTile: '#EAF2FF',
  bgSurface: '#FFFFFF',
  bgElevated: '#F5F5F5',
  textPrimary: '#2C2C2C',
  textSecondary: '#9A958F',
  textMuted: '#B5AFA8',
  borderDefault: '#DDD8D0',
  borderSubtle: '#EDEBE7',
  accent: '#8B9A7D',
  accentSoft: '#208B9A7D',
  success: '#22C55E',
  danger: '#EF4444',
  overlay: '#80000000',
  onAccent: '#FFFFFF',
};

export const DARK_PALETTE: ThemePalette = {
  bgPrimary: '#1C1C1E',
  action: '#90DABB',
  onAction: '#10372C',
  secondaryLabel: '#B5B9B6',
  segmentTrack: '#303033',
  fileIcon: '#9EC5FF',
  fileTile: '#25364C',
  bgSurface: '#242426',
  bgElevated: '#2C2C2E',
  textPrimary: '#E5E2DC',
  textSecondary: '#8A8880',
  textMuted: '#6B6860',
  borderDefault: '#3A3A3C',
  borderSubtle: '#2E2E30',
  accent: '#8B9A7D',
  accentSoft: '#288B9A7D',
  success: '#22C55E',
  danger: '#EF4444',
  overlay: '#99000000',
  onAccent: '#FFFFFF',
};

export function resolveThemeMode(pref: ThemePreference, systemDark: boolean): ThemeMode {
  if (pref === 'light') {
    return 'light';
  }
  if (pref === 'dark') {
    return 'dark';
  }
  return systemDark ? 'dark' : 'light';
}

export function resolvePalette(pref: ThemePreference, systemDark: boolean): ThemePalette {
  return resolveThemeMode(pref, systemDark) === 'dark' ? DARK_PALETTE : LIGHT_PALETTE;
}

export function getDeviceColor(deviceType: string): string {
  switch (deviceType) {
    case 'web':
      return '#3B82F6';
    case 'android':
      return '#22C55E';
    case 'ios':
      return '#A855F7';
    case 'desktop':
      return '#F97316';
    case 'harmony':
      return '#8B9A7D';
    default:
      return '#6B7280';
  }
}
