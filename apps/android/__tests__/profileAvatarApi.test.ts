import { apiClient } from '../src/infrastructure/http/apiClient';

jest.mock('../src/infrastructure/http/apiClient', () => ({
  apiClient: {
    request: jest.fn(),
    requestMultipart: jest.fn(),
  },
}));

import { uploadProfileAvatar } from '../src/features/profile/api/profileAvatarApi';

const requestMultipart = apiClient.requestMultipart as jest.Mock;

beforeEach(() => {
  requestMultipart.mockReset();
});

test('uploads a profile photo through the avatar endpoint and returns its verified reference', async () => {
  requestMultipart.mockResolvedValue({
    media_url: '/api/media/avatars/0af0a8bd-9381-4778-95a8-82bf59b1ef2f',
    media_name: 'profile.webp',
    media_mime_type: 'image/webp',
    media_size_bytes: 4096,
    suggested_message_type: 'photo',
  });

  await expect(
    uploadProfileAvatar({
      uri: 'file:///private/profile.webp',
      name: 'profile.webp',
      mimeType: 'image/webp',
      sizeBytes: 4096,
    }),
  ).resolves.toBe('/api/media/avatars/0af0a8bd-9381-4778-95a8-82bf59b1ef2f');

  expect(requestMultipart).toHaveBeenCalledWith('/api/uploads/avatar', {
    method: 'POST',
    formData: expect.any(FormData),
  });
});
