import { act, create } from 'react-test-renderer';

import { consumePendingProfileLink } from '../src/navigation/pendingProfileLink';
import { AppRoot } from '../src/app/AppRoot';

const mockGetInitialURL = jest.fn();
const mockRemoveLinkListener = jest.fn();

function mockAppNavigator() {
  return null;
}

jest.mock('react-native', () => ({
  ActivityIndicator: 'ActivityIndicator',
  Linking: {
    addEventListener: jest.fn(() => ({ remove: mockRemoveLinkListener })),
    getInitialURL: (...args: unknown[]) => mockGetInitialURL(...args),
  },
  StyleSheet: { create: (styles: object) => styles },
  Text: 'Text',
  View: 'View',
}));

jest.mock('../src/features/auth/session/useSession', () => ({
  useSession: () => ({
    session: {
      accessToken: 'access-token',
      user: { legalDocumentsCurrent: true },
    },
    status: 'signedIn',
  }),
}));

jest.mock('../src/localization/I18nProvider', () => ({
  useI18n: () => ({ isLoading: false }),
}));

jest.mock('../src/theme/ThemeProvider', () => ({
  useTheme: () => ({ colors: { canvas: '#000' }, isLoading: false }),
  useThemedStyles: () => ({}),
}));

jest.mock('../src/features/calls/CallOverlay', () => ({ CallOverlay: 'CallOverlay' }));
jest.mock('../src/features/calls/DirectCallProvider', () => ({
  DirectCallProvider: ({ children }: { children: unknown }) => children,
}));
jest.mock('../src/features/settings/AppUpdateProvider', () => ({
  AppUpdateProvider: ({ children }: { children: unknown }) => children,
}));
jest.mock('../src/features/realtime/RealtimeProvider', () => ({
  RealtimeProvider: ({ children }: { children: unknown }) => children,
}));
jest.mock('../src/navigation/AppNavigator', () => ({ AppNavigator: mockAppNavigator }));
jest.mock('../src/features/auth/screens/LegalAcceptanceScreen', () => ({ LegalAcceptanceScreen: 'LegalAcceptanceScreen' }));
jest.mock('../src/features/auth/screens/PasswordRecoveryScreen', () => ({ PasswordRecoveryScreen: 'PasswordRecoveryScreen' }));
jest.mock('../src/features/auth/screens/RegisterScreen', () => ({ RegisterScreen: 'RegisterScreen' }));
jest.mock('../src/features/auth/screens/RegistrationSetupScreen', () => ({ RegistrationSetupScreen: 'RegistrationSetupScreen' }));
jest.mock('../src/features/auth/screens/SignInScreen', () => ({ SignInScreen: 'SignInScreen' }));
jest.mock('../src/ui/HaloMark', () => ({ HaloMark: 'HaloMark' }));

function flushAsyncWork(): Promise<void> {
  return new Promise(resolve => setTimeout(resolve, 0));
}

beforeEach(() => {
  consumePendingProfileLink();
  mockGetInitialURL.mockReset();
  mockRemoveLinkListener.mockReset();
});

test('keeps the initial profile link until the signed-in navigator can consume it', async () => {
  let resolveInitialUrl: (url: string | null) => void = () => undefined;
  mockGetInitialURL.mockImplementation(() => new Promise<string | null>(resolve => {
    resolveInitialUrl = resolve;
  }));
  let component: ReturnType<typeof create> | undefined;

  await act(async () => {
    component = create(<AppRoot />);
  });

  expect(component!.root.findAllByType(mockAppNavigator)).toHaveLength(0);

  await act(async () => {
    resolveInitialUrl('https://aramsg.ru/u/alice');
    await flushAsyncWork();
  });

  expect(component!.root.findAllByType(mockAppNavigator)).toHaveLength(1);
  expect(consumePendingProfileLink()).toBe('https://aramsg.ru/u/alice');

  await act(async () => {
    component!.unmount();
  });
});
