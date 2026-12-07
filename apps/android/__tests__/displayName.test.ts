import {
  isValidDisplayName,
  normalizeDisplayName,
} from '../src/features/profile/displayName';

test.each([
  'Анна-Мария',
  'O’Connor',
  'Ara Chat',
  '李 明',
])('accepts a valid display name: %s', value => {
  expect(isValidDisplayName(value)).toBe(true);
});

test.each([
  '',
  'А',
  'Анна2',
  'Анна  Мария',
  '-Анна',
  'Анна-',
  'Анна🙂',
])('rejects an invalid display name: %s', value => {
  expect(isValidDisplayName(value)).toBe(false);
});

test('trims and normalizes a display name before it is sent to the API', () => {
  expect(normalizeDisplayName('  E\u0301lodie  ')).toBe('Élodie');
});
