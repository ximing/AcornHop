export const theme = {
  light: {
    bgPrimary: '#F8F7F2',
    bgAuth: '#F2FCF7',
    authPrimary: '#A4EECB',
    onAuthPrimary: '#152D24',
    authSecondary: '#DCF8EB',
    bgSurface: '#FFFFFF',
    bgElevated: '#E8F0E9',
    bgSidebar: '#EDF2EA',
    bgHeader: '#FFFFFF',
    bgOverlay: 'rgba(0, 0, 0, 0.5)',
    primary: '#125345',
    primaryHover: '#0E493C',
    primaryPressed: '#0B392F',
    onPrimary: '#FFFFFF',
    secondary: '#536B60',
    secondaryHover: '#3D564C',
    accent: '#17634F',
    accentSoft: 'rgba(23, 99, 79, 0.10)',
    brandWarm: '#AB471C',
    textPrimary: '#20372F',
    textSecondary: '#536B60',
    textMuted: '#5D7167',
    textFaint: '#65786E',
    textDisabled: '#BDCBBF',
    onSurface: '#20372F',
    borderSubtle: '#DCE5DC',
    borderFocus: '#17634F',
    scrollbarThumb: '#799889',
    scrollbarThumbHover: '#4E7261',
    success: '#198055',
    warning: '#ca8a04',
    error: '#dc2626',
    info: '#2563eb',
  },
  dark: {
    bgPrimary: '#101010',
    bgAuth: '#101010',
    authPrimary: '#EAEAEA',
    onAuthPrimary: '#161616',
    authSecondary: '#2A2A2A',
    bgSurface: '#1C1C1C',
    bgElevated: '#2A2A2A',
    bgSidebar: '#161616',
    bgHeader: '#1C1C1C',
    bgOverlay: 'rgba(0, 0, 0, 0.7)',
    primary: '#EAEAEA',
    primaryHover: '#FAFAFA',
    primaryPressed: '#CDCDCD',
    onPrimary: '#161616',
    secondary: '#C2C2C2',
    secondaryHover: '#DEDEDE',
    accent: '#EAEAEA',
    accentSoft: 'rgba(255, 255, 255, 0.12)',
    brandWarm: '#FFAE73',
    textPrimary: '#F5F5F5',
    textSecondary: '#C2C2C2',
    textMuted: '#A6A6A6',
    textFaint: '#8E8E8E',
    textDisabled: '#727272',
    onSurface: '#F5F5F5',
    borderSubtle: '#393939',
    borderFocus: '#EAEAEA',
    scrollbarThumb: '#656565',
    scrollbarThumbHover: '#909090',
    success: '#73D7A1',
    warning: '#fbbf24',
    error: '#f87171',
    info: '#60a5fa',
  },
} as const satisfies Record<'light' | 'dark', Theme>;

export type Theme = {
  bgPrimary: string;
  bgAuth: string;
  authPrimary: string;
  onAuthPrimary: string;
  authSecondary: string;
  bgSurface: string;
  bgElevated: string;
  bgSidebar: string;
  bgHeader: string;
  bgOverlay: string;
  primary: string;
  primaryHover: string;
  primaryPressed: string;
  onPrimary: string;
  secondary: string;
  secondaryHover: string;
  accent: string;
  accentSoft: string;
  brandWarm: string;
  textPrimary: string;
  textSecondary: string;
  textMuted: string;
  textFaint: string;
  textDisabled: string;
  onSurface: string;
  borderSubtle: string;
  borderFocus: string;
  scrollbarThumb: string;
  scrollbarThumbHover: string;
  success: string;
  warning: string;
  error: string;
  info: string;
};

export type ThemeMode = 'light' | 'dark' | 'system';
export const storageKey = 'zen-send-theme';

export function getSystemTheme(): 'light' | 'dark' {
  return window.matchMedia('(prefers-color-scheme: dark)').matches ? 'dark' : 'light';
}

export function getResolvedTheme(mode: ThemeMode): 'light' | 'dark' {
  return mode === 'system' ? getSystemTheme() : mode;
}
