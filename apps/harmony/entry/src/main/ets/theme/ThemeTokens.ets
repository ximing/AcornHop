import { ThemeMode, ThemePreference } from '../model/Types';

export interface ThemePalette {
  bgPrimary: string;
  bgAuth: string;
  authPrimary: string;
  onAuthPrimary: string;
  authSecondary: string;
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
  bgAuth: '#F2FCF7',
  authPrimary: '#A4EECB',
  onAuthPrimary: '#152D24',
  authSecondary: '#DCF8EB',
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
  danger: '#B42318',
  overlay: '#80000000',
  onAccent: '#FFFFFF',
};

export const DARK_PALETTE: ThemePalette = {
  bgPrimary: '#101010',
  bgAuth: '#101010',
  authPrimary: '#EAEAEA',
  onAuthPrimary: '#161616',
  authSecondary: '#2A2A2A',
  action: '#EAEAEA',
  onAction: '#161616',
  secondaryLabel: '#C2C2C2',
  segmentTrack: '#2A2A2A',
  fileTile: '#25364C',
  bgSurface: '#1C1C1C',
  bgElevated: '#2A2A2A',
  textPrimary: '#F5F5F5',
  textSecondary: '#C2C2C2',
  textMuted: '#A6A6A6',
  borderDefault: '#4D4D4D',
  borderSubtle: '#393939',
  accent: '#EAEAEA',
  accentSoft: '#1FFFFFFF',
  brandWarm: '#FFAE73',
  success: '#73D7A1',
  danger: '#FF8A83',
  overlay: '#99000000',
  onAccent: '#161616',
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
