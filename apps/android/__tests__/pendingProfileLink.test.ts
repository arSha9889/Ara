import {
  consumePendingProfileLink,
  savePendingProfileLink,
} from '../src/navigation/pendingProfileLink';

beforeEach(() => {
  consumePendingProfileLink();
});

test('keeps a valid profile link until the signed-in navigator consumes it', () => {
  savePendingProfileLink('https://aramsg.ru/u/alice');

  expect(consumePendingProfileLink()).toBe('https://aramsg.ru/u/alice');
  expect(consumePendingProfileLink()).toBeNull();
});

test('does not retain unrelated or malformed links', () => {
  savePendingProfileLink('https://example.com/u/alice');
  savePendingProfileLink('https://aramsg.ru/u/a!ice');

  expect(consumePendingProfileLink()).toBeNull();
});
