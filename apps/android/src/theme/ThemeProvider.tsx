import { createContext, useCallback, useContext, useEffect, useMemo, useState, type ReactNode } from 'react';
import { useColorScheme } from 'react-native';

import { createSharedStyles, paletteThemes, themes, type AppColors, type ThemeMode, type ThemePalette, type ThemePreference } from './theme';
import { themePaletteStore, themeStore } from './themeStore';

interface ThemeContextValue {
  colors: AppColors;
  mode: ThemeMode;
  palette: ThemePalette;
  preference: ThemePreference;
  isLoading: boolean;
  sharedStyles: ReturnType<typeof createSharedStyles>;
  setPreference(preference: ThemePreference): Promise<void>;
  setPalette(palette: ThemePalette): Promise<void>;
}

const fallbackColors = themes.dark;
const fallbackTheme: ThemeContextValue = {
  colors: fallbackColors,
  isLoading: false,
  mode: 'dark',
  palette: 'green',
  preference: 'dark',
  setPreference: async () => undefined,
  setPalette: async () => undefined,
  sharedStyles: createSharedStyles(fallbackColors),
};

const ThemeContext = createContext<ThemeContextValue>(fallbackTheme);

function resolveMode(preference: ThemePreference, systemScheme: 'light' | 'dark' | null | undefined): ThemeMode {
  return preference === 'system' ? (systemScheme === 'light' ? 'light' : 'dark') : preference;
}

export function ThemeProvider({ children }: { children: ReactNode }) {
  const systemScheme = useColorScheme();
  const [preference, setCurrentPreference] = useState<ThemePreference>('dark');
  const [palettePreference, setCurrentPalette] = useState<ThemePalette>('green');
  const [isLoading, setIsLoading] = useState(true);
  const mode = resolveMode(preference, systemScheme);
  const palette = paletteThemes[palettePreference][mode];

  useEffect(() => {
    Promise.all([themeStore.load('dark'), themePaletteStore.load('green')])
      .then(([nextPreference, nextPalette]) => {
        setCurrentPreference(nextPreference);
        setCurrentPalette(nextPalette);
      })
      .catch(() => undefined)
      .finally(() => setIsLoading(false));
  }, []);

  const setPreference = useCallback(async (nextPreference: ThemePreference) => {
    try {
      await themeStore.save(nextPreference);
    } catch {
      // Applying a visual preference must not depend on secure-storage availability.
    }
    setCurrentPreference(nextPreference);
  }, []);

  const setPalette = useCallback(async (nextPalette: ThemePalette) => {
    try {
      await themePaletteStore.save(nextPalette);
    } catch {
      // Applying a visual preference must not depend on secure-storage availability.
    }
    setCurrentPalette(nextPalette);
  }, []);

  const sharedStyles = useMemo(() => createSharedStyles(palette), [palette]);
  const value = useMemo(
    () => ({
      colors: palette,
      mode,
      palette: palettePreference,
      preference,
      isLoading,
      sharedStyles,
      setPreference,
      setPalette,
    }),
    [isLoading, mode, palette, palettePreference, preference, setPalette, setPreference, sharedStyles],
  );

  return <ThemeContext.Provider value={value}>{children}</ThemeContext.Provider>;
}

export function useTheme(): ThemeContextValue {
  return useContext(ThemeContext);
}

export function useThemedStyles<T>(factory: (colors: AppColors) => T): T {
  const { colors } = useTheme();
  return useMemo(() => factory(colors), [colors, factory]);
}
