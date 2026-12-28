jest.mock('react-native', () => ({
  NativeModules: {
    AppConfig: {
      apiBaseUrl: 'https://api.example.test',
    },
  },
}));

jest.mock('react-native-keychain', () => ({
  getGenericPassword: jest.fn(),
  setGenericPassword: jest.fn(),
  resetGenericPassword: jest.fn(),
}));

import { ApiClient, ApiError } from '../src/infrastructure/http/apiClient';
import { SecureSessionStore, type AuthSession } from '../src/infrastructure/storage/sessionStore';

const originalFetch = globalThis.fetch;

afterEach(() => {
  globalThis.fetch = originalFetch;
});

test('preserves a stable API error code from a failed JSON response', async () => {
  const fetchMock = jest.fn().mockResolvedValue({
    ok: false,
    status: 403,
    json: jest.fn().mockResolvedValue({
      code: 'interaction_blocked',
      detail: 'This action is not available.',
    }),
  } as unknown as Response);
  globalThis.fetch = fetchMock as typeof fetch;

  const client = new ApiClient(new SecureSessionStore());
  let receivedError: unknown;

  try {
    await client.request('/api/chats/chat-1/messages', { requiresAuth: false });
  } catch (error) {
    receivedError = error;
  }

  expect(receivedError).toBeInstanceOf(ApiError);
  expect(receivedError).toMatchObject({
    status: 403,
    code: 'interaction_blocked',
    detail: 'This action is not available.',
  });

  expect(fetchMock).toHaveBeenCalledWith('https://api.example.test/api/chats/chat-1/messages', {
    method: 'GET',
    headers: { Accept: 'application/json' },
    body: undefined,
    signal: undefined,
  });
});

test('sends multipart data with bearer authorization and without a JSON content type', async () => {
  const fetchMock = jest.fn().mockResolvedValue({
    ok: true,
    status: 200,
    json: jest.fn().mockResolvedValue({ uploaded: true }),
  } as unknown as Response);
  globalThis.fetch = fetchMock as typeof fetch;
  const store = {
    loadSession: jest.fn().mockResolvedValue({
      accessToken: 'access-token',
      refreshToken: 'refresh-token',
      user: { id: 'user-1', nexusId: '1', status: 'active', legalDocumentsCurrent: true },
    }),
  } as unknown as SecureSessionStore;
  const formData = new FormData();
  formData.append('file', 'content');

  await expect(
    new ApiClient(store).requestMultipart('/api/uploads', {
      method: 'POST',
      formData,
    }),
  ).resolves.toEqual({ uploaded: true });

  expect(fetchMock).toHaveBeenCalledWith('https://api.example.test/api/uploads', {
    method: 'POST',
    headers: {
      Accept: 'application/json',
      Authorization: 'Bearer access-token',
    },
    body: formData,
    signal: undefined,
  });
});

test('retries a private-media operation once after native authorization failure', async () => {
  const fetchMock = jest.fn().mockResolvedValue({
    ok: true,
    status: 200,
    json: jest.fn().mockResolvedValue({
      access_token: 'renewed-access-token',
      refresh_token: 'renewed-refresh-token',
    }),
  } as unknown as Response);
  globalThis.fetch = fetchMock as typeof fetch;
  const initialSession = {
    accessToken: 'expired-access-token',
    refreshToken: 'refresh-token',
    user: { id: 'user-1', nexusId: '1', status: 'active', legalDocumentsCurrent: true },
  };
  let currentSession: AuthSession | null = initialSession;
  const store = {
    loadSession: jest.fn().mockImplementation(async () => currentSession),
    saveSessionIfCurrent: jest.fn().mockImplementation(async (_expected: AuthSession, refreshed: AuthSession) => {
      currentSession = refreshed;
      return true;
    }),
  } as unknown as SecureSessionStore;
  const operation = jest
    .fn()
    .mockRejectedValueOnce({ code: 'MEDIA_UNAUTHORIZED' })
    .mockResolvedValueOnce('file:///cache/private-media.pdf');

  await expect(new ApiClient(store).withAuthRetry(operation)).resolves.toBe(
    'file:///cache/private-media.pdf',
  );

  expect(operation).toHaveBeenNthCalledWith(1, 'expired-access-token');
  expect(operation).toHaveBeenNthCalledWith(2, 'renewed-access-token');
  expect(fetchMock).toHaveBeenCalledWith('https://api.example.test/api/auth/refresh', {
    method: 'POST',
    headers: { Accept: 'application/json', 'Content-Type': 'application/json' },
    body: JSON.stringify({ refresh_token: 'refresh-token' }),
    signal: undefined,
  });
});

test('preserves Kazakh returned by a refresh response', async () => {
  const fetchMock = jest.fn().mockResolvedValue({
    ok: true,
    status: 200,
    json: jest.fn().mockResolvedValue({
      access_token: 'renewed-access-token',
      refresh_token: 'renewed-refresh-token',
      user: {
        id: 'user-1',
        nexus_id: '1',
        status: 'active',
        legal_documents_current: true,
        profile: { language: 'kk' },
      },
    }),
  } as unknown as Response);
  globalThis.fetch = fetchMock as typeof fetch;
  const initialSession: AuthSession = {
    accessToken: 'expired-access-token',
    refreshToken: 'refresh-token',
    user: { id: 'user-1', nexusId: '1', status: 'active', legalDocumentsCurrent: true },
  };
  let currentSession: AuthSession | null = initialSession;
  const store = {
    loadSession: jest.fn().mockImplementation(async () => currentSession),
    saveSessionIfCurrent: jest.fn().mockImplementation(async (_expected: AuthSession, refreshed: AuthSession) => {
      currentSession = refreshed;
      return true;
    }),
  } as unknown as SecureSessionStore;

  await expect(new ApiClient(store).withAuthRetry(jest.fn().mockRejectedValueOnce({ code: 'MEDIA_UNAUTHORIZED' }).mockResolvedValueOnce(undefined))).resolves.toBeUndefined();

  expect(currentSession?.user.language).toBe('kk');
});

test('does not restore an old account when its refresh completes late', async () => {
  const initialSession: AuthSession = {
    accessToken: 'expired-access-token-a',
    refreshToken: 'refresh-token-a',
    user: { id: 'user-a', nexusId: '1', status: 'active', legalDocumentsCurrent: true },
  };
  const nextSession: AuthSession = {
    accessToken: 'access-token-b',
    refreshToken: 'refresh-token-b',
    user: { id: 'user-b', nexusId: '2', status: 'active', legalDocumentsCurrent: true },
  };
  let currentSession: AuthSession | null = initialSession;
  let resolveRefresh!: (response: Response) => void;
  const refreshResponse = new Promise<Response>(resolve => {
    resolveRefresh = resolve;
  });
  let signalRefreshStarted!: () => void;
  const refreshStarted = new Promise<void>(resolve => {
    signalRefreshStarted = resolve;
  });
  const fetchMock = jest
    .fn()
    .mockResolvedValueOnce({ ok: false, status: 401, json: jest.fn() } as unknown as Response)
    .mockImplementationOnce(() => {
      signalRefreshStarted();
      return refreshResponse;
    });
  globalThis.fetch = fetchMock as typeof fetch;
  const store = {
    loadSession: jest.fn().mockImplementation(async () => currentSession),
    clearSessionIfCurrent: jest.fn().mockImplementation(async (expected: AuthSession) => {
      if (!currentSession || currentSession.user.id !== expected.user.id || currentSession.refreshToken !== expected.refreshToken) {
        return false;
      }
      currentSession = null;
      return true;
    }),
    saveSessionIfCurrent: jest.fn().mockImplementation(async (expected: AuthSession, refreshed: AuthSession) => {
      if (!currentSession || currentSession.user.id !== expected.user.id || currentSession.refreshToken !== expected.refreshToken) {
        return false;
      }
      currentSession = refreshed;
      return true;
    }),
  } as unknown as SecureSessionStore;

  const request = new ApiClient(store).request('/api/chats');
  await refreshStarted;
  currentSession = nextSession;
  resolveRefresh({
    ok: true,
    status: 200,
    json: jest.fn().mockResolvedValue({
      access_token: 'renewed-access-token-a',
      refresh_token: 'refresh-token-a',
    }),
  } as unknown as Response);

  await expect(request).rejects.toMatchObject({ status: 401 });
  expect(currentSession).toBe(nextSession);
  expect(fetchMock).toHaveBeenCalledTimes(2);
});

test('does not clear a newer account when an old refresh is rejected', async () => {
  const initialSession: AuthSession = {
    accessToken: 'expired-access-token-a',
    refreshToken: 'refresh-token-a',
    user: { id: 'user-a', nexusId: '1', status: 'active', legalDocumentsCurrent: true },
  };
  const nextSession: AuthSession = {
    accessToken: 'access-token-b',
    refreshToken: 'refresh-token-b',
    user: { id: 'user-b', nexusId: '2', status: 'active', legalDocumentsCurrent: true },
  };
  let currentSession: AuthSession | null = initialSession;
  let resolveRefresh!: (response: Response) => void;
  const refreshResponse = new Promise<Response>(resolve => {
    resolveRefresh = resolve;
  });
  let signalRefreshStarted!: () => void;
  const refreshStarted = new Promise<void>(resolve => {
    signalRefreshStarted = resolve;
  });
  const fetchMock = jest
    .fn()
    .mockResolvedValueOnce({ ok: false, status: 401, json: jest.fn() } as unknown as Response)
    .mockImplementationOnce(() => {
      signalRefreshStarted();
      return refreshResponse;
    });
  globalThis.fetch = fetchMock as typeof fetch;
  const store = {
    loadSession: jest.fn().mockImplementation(async () => currentSession),
    clearSessionIfCurrent: jest.fn().mockImplementation(async (expected: AuthSession) => {
      if (!currentSession || currentSession.user.id !== expected.user.id || currentSession.refreshToken !== expected.refreshToken) {
        return false;
      }
      currentSession = null;
      return true;
    }),
    saveSessionIfCurrent: jest.fn(),
  } as unknown as SecureSessionStore;

  const request = new ApiClient(store).request('/api/chats');
  await refreshStarted;
  currentSession = nextSession;
  resolveRefresh({ ok: false, status: 401, json: jest.fn() } as unknown as Response);

  await expect(request).rejects.toMatchObject({ status: 401 });
  expect(currentSession).toBe(nextSession);
  expect(fetchMock).toHaveBeenCalledTimes(2);
});
