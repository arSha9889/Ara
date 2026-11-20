import type { AndroidReleaseChannel } from '../../config/runtimeConfig';

export const registrationCountryOptions = [
  { code: 'RU', labelKey: 'registrationCountryRussia' },
  { code: 'KZ', labelKey: 'registrationCountryKazakhstan' },
  { code: 'KG', labelKey: 'registrationCountryKyrgyzstan' },
  { code: 'BY', labelKey: 'registrationCountryBelarus' },
  { code: 'UZ', labelKey: 'registrationCountryUzbekistan' },
  { code: 'UA', labelKey: 'registrationCountryUkraine' },
] as const;

export type RegistrationCountry = (typeof registrationCountryOptions)[number]['code'];

export function registrationCountryOptionsForReleaseChannel(
  releaseChannel: AndroidReleaseChannel | null,
): readonly (typeof registrationCountryOptions)[number][] {
  if (releaseChannel !== 'rustore') {
    return registrationCountryOptions;
  }

  return registrationCountryOptions.filter(option => option.code !== 'UA');
}
