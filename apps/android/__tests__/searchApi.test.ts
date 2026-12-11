import { apiClient } from '../src/infrastructure/http/apiClient';
import {
  getPublicUser,
  matchPhoneContacts,
  normalizeUserSearchQuery,
  phoneContactMatchBatchSize,
  searchPublicUsers,
} from '../src/features/search/api/searchApi';

jest.mock('../src/infrastructure/http/apiClient', () => ({
  apiClient: {
    request: jest.fn(),
  },
}));

const request = apiClient.request as jest.Mock;

beforeEach(() => {
  request.mockReset();
});

test('normalizes a username search and encodes it for the user search endpoint', async () => {
  request.mockResolvedValue([]);

  expect(normalizeUserSearchQuery('  @hello world  ')).toBe('hello world');
  await searchPublicUsers('  @hello world  ');

  expect(request).toHaveBeenCalledWith('/api/users/search?query=hello%20world');
});

test('normalizes and encodes an identifier for a single public profile', async () => {
  request.mockResolvedValue({ id: 'user-1', is_official: false, profile: null });

  await getPublicUser('  @alice/bob  ');

  expect(request).toHaveBeenCalledWith('/api/users/alice%2Fbob');
});

test('sends only contact IDs and phone numbers to the authenticated matching endpoint', async () => {
  request.mockResolvedValue([]);

  await matchPhoneContacts([
    { contactId: 'contact-7', phoneNumbers: ['+7 999 123-45-67'] },
  ]);

  expect(phoneContactMatchBatchSize).toBe(200);
  expect(request).toHaveBeenCalledWith('/api/users/contacts/match', {
    body: {
      contacts: [{ contact_id: 'contact-7', phone_numbers: ['+7 999 123-45-67'] }],
    },
    method: 'POST',
  });
});
