import { act, create } from 'react-test-renderer';

import { SearchScreen } from '../src/features/search/screens/SearchScreen';

const mockBlockUser = jest.fn();
const mockGetDevicePhoneContacts = jest.fn();
const mockMatchPhoneContacts = jest.fn();
const mockOpenPhoneContactInvite = jest.fn();
const mockPermissionRequest = jest.fn();
let mockUsername: string | undefined = 'alice';
const translate = (key: string) => key;

jest.mock('react-native', () => ({
  ActivityIndicator: 'ActivityIndicator',
  Alert: { alert: jest.fn() },
  PermissionsAndroid: {
    PERMISSIONS: { READ_CONTACTS: 'android.permission.READ_CONTACTS' },
    RESULTS: { GRANTED: 'granted' },
    request: (...args: unknown[]) => mockPermissionRequest(...args),
  },
  Platform: { OS: 'android' },
  Pressable: 'Pressable',
  StyleSheet: { create: (styles: object) => styles, hairlineWidth: 1 },
  Text: 'Text',
  TextInput: 'TextInput',
  View: 'View',
}));

jest.mock('@react-navigation/native', () => ({
  useFocusEffect: jest.fn(),
  useNavigation: () => ({ navigate: jest.fn() }),
  useRoute: () => ({ params: undefined }),
}));

jest.mock('../src/features/auth/session/useSession', () => ({
  useSession: () => ({ session: { user: { id: 'me', username: mockUsername } } }),
}));

jest.mock('../src/features/auth/authError', () => ({
  authErrorKey: () => 'errorUnavailable',
}));

jest.mock('../src/localization/I18nProvider', () => ({
  useI18n: () => ({ t: translate }),
}));

jest.mock('../src/theme/ThemeProvider', () => ({
  useTheme: () => ({ colors: {}, sharedStyles: { eyebrow: {}, title: {} } }),
  useThemedStyles: () => ({}),
}));

jest.mock('../src/features/calls/DirectCallProvider', () => ({
  useDirectCall: () => ({ call: null, startCall: jest.fn(), startVideoCall: jest.fn() }),
}));

jest.mock('../src/features/chats/api/chatApi', () => ({ createDirectChatForUser: jest.fn() }));
jest.mock('../src/features/chats/components/ChatAvatar', () => ({ ChatAvatar: 'ChatAvatar' }));
jest.mock('../src/features/safety/api/safetyApi', () => ({ blockUser: (...args: unknown[]) => mockBlockUser(...args) }));
jest.mock('../src/features/safety/components/ReportUserSheet', () => ({ ReportUserSheet: () => null }));
jest.mock('../src/ui/AppScreen', () => ({ AppScreen: 'AppScreen' }));
jest.mock('../src/ui/EmptyState', () => ({ EmptyState: 'EmptyState' }));
jest.mock('../src/ui/Icon', () => ({ Icon: 'Icon' }));
jest.mock('../src/ui/InterfaceIcon', () => ({ InterfaceIcon: 'InterfaceIcon' }));
jest.mock('../src/ui/PrimaryButton', () => ({ PrimaryButton: 'PrimaryButton' }));
jest.mock('../src/ui/AnimatedBottomSheet', () => {
  const React = require('react');

  return {
    AnimatedBottomSheet: ({ children, visible }: { children: unknown; visible: boolean }) => visible
      ? React.createElement(React.Fragment, null, children)
      : null,
  };
});

jest.mock('../src/features/search/api/searchApi', () => ({
  getPublicUser: jest.fn(),
  matchPhoneContacts: (...args: unknown[]) => mockMatchPhoneContacts(...args),
  normalizeUserSearchQuery: (query: string) => query.trim().replace(/^@/, ''),
  phoneContactMatchBatchSize: 200,
  searchPublicUsers: jest.fn(),
}));

jest.mock('../src/features/search/phoneContacts', () => ({
  getDevicePhoneContacts: (...args: unknown[]) => mockGetDevicePhoneContacts(...args),
  openPhoneContactInvite: (...args: unknown[]) => mockOpenPhoneContactInvite(...args),
}));

function flushAsyncWork(): Promise<void> {
  return new Promise(resolve => setTimeout(resolve, 0));
}

function pressByLabel(component: ReturnType<typeof create>, label: string) {
  const control = component.root.findAll(node => node.props.accessibilityLabel === label)[0];

  expect(control).toBeDefined();
  return control.props.onPress as () => void;
}

async function syncContacts(component: ReturnType<typeof create>) {
  await act(async () => {
    pressByLabel(component, 'contactsSyncAction')();
    await flushAsyncWork();
  });
}

beforeEach(() => {
  mockUsername = 'alice';
  mockBlockUser.mockReset();
  mockGetDevicePhoneContacts.mockReset();
  mockMatchPhoneContacts.mockReset();
  mockOpenPhoneContactInvite.mockReset();
  mockPermissionRequest.mockReset();
  mockPermissionRequest.mockResolvedValue('granted');
  mockGetDevicePhoneContacts.mockResolvedValue([
    { id: 'contact-1', name: 'Мира', phoneNumbers: ['+7 999 123-45-67'] },
  ]);
  mockMatchPhoneContacts.mockResolvedValue([]);
  mockOpenPhoneContactInvite.mockResolvedValue(undefined);
});

test('offers installation and profile invitations, then opens the SMS handoff with the selected message', async () => {
  let component: ReturnType<typeof create> | undefined;

  await act(async () => {
    component = create(<SearchScreen />);
    await flushAsyncWork();
  });

  await syncContacts(component!);

  await act(async () => {
    pressByLabel(component!, 'contactsInvite: Мира')();
  });

  expect(pressByLabel(component!, 'contactsInviteInstallLink')).toBeDefined();
  expect(pressByLabel(component!, 'contactsInviteProfileLink')).toBeDefined();

  await act(async () => {
    pressByLabel(component!, 'contactsInviteInstallLink')();
    await flushAsyncWork();
  });

  expect(mockOpenPhoneContactInvite).toHaveBeenCalledWith(
    '+7 999 123-45-67',
    'contactsInviteMessage',
  );

  await act(async () => {
    pressByLabel(component!, 'contactsInvite: Мира')();
  });

  await act(async () => {
    pressByLabel(component!, 'contactsInviteProfileLink')();
    await flushAsyncWork();
  });

  expect(mockOpenPhoneContactInvite).toHaveBeenLastCalledWith(
    '+7 999 123-45-67',
    'contactsInviteProfileMessage https://aramsg.ru/u/alice',
  );
});

test('disables the profile invitation when the account has no valid username', async () => {
  mockUsername = 'not valid';
  let component: ReturnType<typeof create> | undefined;

  await act(async () => {
    component = create(<SearchScreen />);
    await flushAsyncWork();
  });

  await syncContacts(component!);

  await act(async () => {
    pressByLabel(component!, 'contactsInvite: Мира')();
  });

  const profileInvitation = component!.root.findAll(
    node => node.props.accessibilityLabel === 'contactsInviteProfileLink',
  )[0];

  expect(profileInvitation.props.disabled).toBe(true);
  expect(profileInvitation.props.accessibilityState).toEqual({ disabled: true });
});
