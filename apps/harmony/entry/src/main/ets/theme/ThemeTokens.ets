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
  fileTile: string;
  accent: string;
  accentSoft: string;
  brandWarm: string;
  success: string;
  danger: string;
  overlay: string;
  onAccent: string;
}

export const LIGHT_PALETTE: ThemePalette = {
  bgPrimary: '#F8F7F2',
  action: '#17634F',
  onAction: '#FFFFFF',
  secondaryLabel: '#536B60',
  segmentTrack: '#E2EAE2',
  fileTile: '#EAF2FF',
  bgSurface: '#FFFFFF',
  bgElevated: '#E8F0E9',
  textPrimary: '#20372F',
  textSecondary: '#536B60',
  textMuted: '#65786E',
  borderDefault: '#D2DFD4',
  borderSubtle: '#DCE5DC',
  accent: '#17634F',
  accentSoft: '#1A17634F',
  brandWarm: '#AB471C',
  success: '#198055',
  danger: '#EF4444',
  overlay: '#80000000',
  onAccent: '#FFFFFF',
};

export const DARK_PALETTE: ThemePalette = {
  bgPrimary: '#14221E',
  action: '#87DBB4',
  onAction: '#102E23',
  secondaryLabel: '#B8CBC0',
  segmentTrack: '#293E35',
  fileTile: '#25364C',
  bgSurface: '#1E3029',
  bgElevated: '#293E35',
  textPrimary: '#F6F3E9',
  textSecondary: '#B8CBC0',
  textMuted: '#9AB1A5',
  borderDefault: '#415D50',
  borderSubtle: '#344D41',
  accent: '#87DBB4',
  accentSoft: '#2487DBB4',
  brandWarm: '#FFAE73',
  success: '#73D7A1',
  danger: '#EF4444',
  overlay: '#99000000',
  onAccent: '#102E23',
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
      return '#23856B';
    default:
      return '#6B7280';
  }
}
