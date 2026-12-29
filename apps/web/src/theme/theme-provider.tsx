import { createContext, useContext, useEffect, useState, type ReactNode } from 'react';
import { theme, storageKey, getSystemTheme, type Theme, type ThemeMode } from './tokens';

interface ThemeContextValue {
  mode: ThemeMode;
  resolvedTheme: 'light' | 'dark';
  colors: Theme;
  setMode: (mode: ThemeMode) => void;
}

const ThemeContext = createContext<ThemeContextValue | null>(null);

function applyCssVariables(colors: Theme) {
  const root = document.documentElement;
  (Object.keys(colors) as Array<keyof Theme>).forEach((key) => {
    // Convert camelCase to kebab-case and prefix with --
    const cssKey = '--' + key.replace(/([A-Z])/g, '-$1').toLowerCase();
    root.style.setProperty(cssKey, colors[key]!);
  });
}

export function ThemeProvider({ children }: { children: ReactNode }) {
  const [mode, setModeState] = useState<ThemeMode>(() => {
    const stored = localStorage.getItem(storageKey);
    if (stored === 'light' || stored === 'dark' || stored === 'system') {
      return stored;
    }
    return 'system';
  });

  const [systemTheme, setSystemTheme] = useState(getSystemTheme);
  const resolvedTheme = mode === 'system' ? systemTheme : mode;
  const colors = theme[resolvedTheme];

  const setMode = (newMode: ThemeMode) => {
    setModeState(newMode);
    localStorage.setItem(storageKey, newMode);
  };

  useEffect(() => {
    applyCssVariables(colors);
    const dark = resolvedTheme === 'dark';
    document.documentElement.classList.toggle('dark', dark);
    document
      .querySelector('meta[name="theme-color"]')
      ?.setAttribute('content', dark ? colors.bgPrimary : colors.authPrimary);
  }, [colors, resolvedTheme]);

  // Listen for theme changes from ThemeService (e.g., toggleTheme from header)
  useEffect(() => {
    const handleThemeChange = (e: Event) => {
      const customEvent = e as CustomEvent<{ mode: ThemeMode }>;
      setModeState(customEvent.detail.mode);
    };

    window.addEventListener('zen-send:themechange', handleThemeChange);
    return () => window.removeEventListener('zen-send:themechange', handleThemeChange);
  }, []);

  // Keep the browser chrome, CSS and React consumers on the same resolved theme.
  useEffect(() => {
    const mediaQuery = window.matchMedia('(prefers-color-scheme: dark)');
    const handleChange = () => setSystemTheme(getSystemTheme());
    mediaQuery.addEventListener('change', handleChange);
    return () => mediaQuery.removeEventListener('change', handleChange);
  }, []);

  return (
    <ThemeContext.Provider value={{ mode, resolvedTheme, colors, setMode }}>
      {children}
    </ThemeContext.Provider>
  );
}

export function useTheme() {
  const context = useContext(ThemeContext);
  if (!context) {
    throw new Error('useTheme must be used within a ThemeProvider');
  }
  return context;
}
