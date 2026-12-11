import { publicProfileUrl, publicProfileUsernameFromUrl } from '../src/features/search/profileLinks';

test('builds the canonical HTTPS profile URL for a valid username', () => {
  expect(publicProfileUrl('  Alice42  ')).toBe('https://aramsg.ru/u/Alice42');
});

test('does not build profile URLs for missing or invalid usernames', () => {
  expect(publicProfileUrl(undefined)).toBeNull();
  expect(publicProfileUrl('a!ice')).toBeNull();
  expect(publicProfileUrl('ab')).toBeNull();
});

test('extracts only canonical public profile URLs', () => {
  expect(publicProfileUsernameFromUrl('https://aramsg.ru/u/alice')).toBe('alice');
  expect(publicProfileUsernameFromUrl('https://aramsg.ru/u/alice/')).toBe('alice');
  expect(publicProfileUsernameFromUrl('http://aramsg.ru/u/alice')).toBeNull();
  expect(publicProfileUsernameFromUrl('https://example.com/u/alice')).toBeNull();
  expect(publicProfileUsernameFromUrl('https://aramsg.ru/u/a!ice')).toBeNull();
});
