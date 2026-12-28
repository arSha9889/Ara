export const supportedLanguages = ['ru', 'en', 'kk'] as const;

export type AppLanguage = (typeof supportedLanguages)[number];

export function isAppLanguage(value: unknown): value is AppLanguage {
  return typeof value === 'string' && supportedLanguages.includes(value as AppLanguage);
}

export function systemLanguage(value: unknown): AppLanguage {
  if (typeof value !== 'string') {
    return 'ru';
  }

  const normalized = value.trim().toLowerCase();

  if (normalized.startsWith('kk')) {
    return 'kk';
  }

  return normalized.startsWith('en') ? 'en' : 'ru';
}

export function localeForLanguage(language: AppLanguage): string {
  switch (language) {
    case 'kk':
      return 'kk-KZ';
    case 'en':
      return 'en-US';
    case 'ru':
      return 'ru-RU';
  }
}
