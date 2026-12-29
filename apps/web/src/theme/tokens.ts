export const theme = {
  light: {
    bgPrimary: '#F8F7F2',
    bgSurface: '#FFFFFF',
    bgElevated: '#E8F0E9',
    bgSidebar: '#EDF2EA',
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
    textMuted: '#65786E',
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
    bgPrimary: '#14221E',
    bgSurface: '#1E3029',
    bgElevated: '#293E35',
    bgSidebar: '#192B24',
    bgHeader: '#1E3029',
    bgOverlay: 'rgba(0, 0, 0, 0.7)',
    primary: '#87DBB4',
    primaryHover: '#A1E4C6',
    primaryPressed: '#6AC79F',
    onPrimary: '#102E23',
    secondary: '#B8CBC0',
    secondaryHover: '#CFDFD5',
    accent: '#87DBB4',
    accentSoft: 'rgba(135, 219, 180, 0.14)',
    brandWarm: '#FFAE73',
    textPrimary: '#F6F3E9',
    textSecondary: '#B8CBC0',
    textMuted: '#9AB1A5',
    textFaint: '#73897C',
    textDisabled: '#576E62',
    onSurface: '#F6F3E9',
    borderSubtle: '#344D41',
    borderFocus: '#87DBB4',
    scrollbarThumb: '#537965',
    scrollbarThumbHover: '#76A18D',
    success: '#73D7A1',
    warning: '#fbbf24',
    error: '#f87171',
    info: '#60a5fa',
  },
} as const satisfies Record<'light' | 'dark', Theme>;

export type Theme = {
  bgPrimary: string;
  bgSurface: string;
  bgElevated: string;
  bgSidebar: string;
  bgHeader?: string;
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
  textFaint?: string;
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
