import { isAppLanguage, localeForLanguage, systemLanguage } from '../src/localization/language';
import { messages, translate } from '../src/localization/messages';

describe('localization', () => {
  it('detects supported system locales', () => {
    expect(systemLanguage('en-US')).toBe('en');
    expect(systemLanguage('EN_gb')).toBe('en');
    expect(systemLanguage('kk-KZ')).toBe('kk');
    expect(systemLanguage('ru-RU')).toBe('ru');
    expect(systemLanguage(undefined)).toBe('ru');
  });

  it('accepts only supported application languages', () => {
    expect(isAppLanguage('ru')).toBe(true);
    expect(isAppLanguage('en')).toBe(true);
    expect(isAppLanguage('kk')).toBe(true);
    expect(isAppLanguage('ky')).toBe(false);
    expect(localeForLanguage('kk')).toBe('kk-KZ');
  });

  it('contains complete localized sign-in text without a fallback dictionary', () => {
    expect(translate('ru', 'signInTitle')).toBe('Войдите в аккаунт');
    expect(translate('en', 'signInTitle')).toBe('Sign in to your account');
    expect(translate('kk', 'signInTitle')).toBe('Аккаунтқа кіріңіз');
    expect(translate('kk', 'languageKazakh')).toBe('Қазақша');
    expect(Object.keys(messages.kk).sort()).toEqual(Object.keys(messages.ru).sort());
  });
});
