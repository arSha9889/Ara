import * as Keychain from 'react-native-keychain';

import type { ThemePalette, ThemePreference } from './theme';

const THEME_SERVICE = 'arachat.messenger.theme';
const THEME_PALETTE_SERVICE = 'arachat.messenger.theme-palette';

function isThemePreference(value: string): value is ThemePreference {
  return value === 'light' || value === 'dark' || value === 'system';
}

function isThemePalette(value: string): value is ThemePalette {
  return value === 'green' || value === 'newYear';
}

export class ThemeStore {
  async load(fallback: ThemePreference): Promise<ThemePreference> {
    const credentials = await Keychain.getGenericPassword({ service: THEME_SERVICE });
    return credentials && isThemePreference(credentials.password) ? credentials.password : fallback;
  }

  async save(preference: ThemePreference): Promise<void> {
    await Keychain.setGenericPassword('theme', preference, {
      service: THEME_SERVICE,
      accessible: Keychain.ACCESSIBLE.WHEN_UNLOCKED_THIS_DEVICE_ONLY,
    });
  }
}

export class ThemePaletteStore {
  async load(fallback: ThemePalette): Promise<ThemePalette> {
    const credentials = await Keychain.getGenericPassword({ service: THEME_PALETTE_SERVICE });
    return credentials && isThemePalette(credentials.password) ? credentials.password : fallback;
  }

  async save(palette: ThemePalette): Promise<void> {
    await Keychain.setGenericPassword('theme-palette', palette, {
      service: THEME_PALETTE_SERVICE,
      accessible: Keychain.ACCESSIBLE.WHEN_UNLOCKED_THIS_DEVICE_ONLY,
    });
  }
}

export const themeStore = new ThemeStore();
export const themePaletteStore = new ThemePaletteStore();
