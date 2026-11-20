import { registrationCountryOptionsForReleaseChannel } from '../src/features/auth/registrationCountry';

test('does not offer Ukraine in the RuStore registration flow', () => {
  expect(registrationCountryOptionsForReleaseChannel('rustore').map(option => option.code)).toEqual([
    'RU',
    'KZ',
    'KG',
    'BY',
    'UZ',
  ]);
});

test('keeps Ukraine available outside the RuStore release channel', () => {
  expect(registrationCountryOptionsForReleaseChannel('direct').map(option => option.code)).toContain('UA');
  expect(registrationCountryOptionsForReleaseChannel(null).map(option => option.code)).toContain('UA');
});
