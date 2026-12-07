import { act, create } from 'react-test-renderer';

const mockGetMyProfile = jest.fn();
const mockPickChatPhoto = jest.fn();
const mockUpdateMyProfile = jest.fn();
const mockUpdateSessionUser = jest.fn();
const mockUpdateUsername = jest.fn();
const mockUploadProfileAvatar = jest.fn();

const uploadedAvatarRef = '/api/media/avatars/0af0a8bd-9381-4778-95a8-82bf59b1ef2f';
const mockCurrentUploadedUser = {
  id: 'user-1',
  nexusId: '1234567890123456',
  status: 'active',
  legalDocumentsCurrent: true,
  displayName: 'Ara Chat',
  username: 'arachat',
  avatarType: 'uploaded',
  avatarRef: uploadedAvatarRef,
  optionalPhone: undefined,
  phonePublic: false,
};

jest.mock('react-native', () => ({
  ActivityIndicator: 'ActivityIndicator',
  Image: 'Image',
  NativeModules: { AppConfig: { apiBaseUrl: 'https://api.example.test' } },
  Pressable: 'Pressable',
  StyleSheet: { create: <T extends object>(styles: T) => styles, hairlineWidth: 1 },
  Text: 'Text',
  TextInput: 'TextInput',
  View: 'View',
}));

jest.mock('../src/features/auth/session/useSession', () => ({
  useSession: () => ({
    session: { user: mockCurrentUploadedUser },
    updateSessionUser: (...args: unknown[]) => mockUpdateSessionUser(...args),
  }),
}));

jest.mock('../src/localization/I18nProvider', () => ({
  useI18n: () => ({ t: (key: string) => key }),
}));

jest.mock('../src/theme/ThemeProvider', () => ({
  useTheme: () => ({
    colors: {
      accent: '#55d',
      accentSelected: '#eef',
      accentSubtle: '#eef',
      danger: '#d55',
      glassBorder: '#ddd',
      input: '#fff',
      onAccent: '#fff',
      primary: '#55d',
      primaryStrong: '#44c',
      text: '#111',
      textFaint: '#777',
      textMuted: '#555',
    },
    sharedStyles: { elevatedCard: {} },
  }),
  useThemedStyles: (createStyles: (colors: Record<string, string>) => object) =>
    createStyles({
      accent: '#55d',
      accentSelected: '#eef',
      accentSubtle: '#eef',
      danger: '#d55',
      glassBorder: '#ddd',
      input: '#fff',
      onAccent: '#fff',
      primary: '#55d',
      primaryStrong: '#44c',
      text: '#111',
      textFaint: '#777',
      textMuted: '#555',
    }),
}));

jest.mock('../src/features/account/components/AccountScreenLayout', () => ({
  AccountScreenLayout: 'AccountScreenLayout',
  useAccountStyles: () => ({
    card: {},
    error: {},
    hint: {},
    input: {},
    label: {},
    success: {},
  }),
}));

jest.mock('../src/ui/Icon', () => ({ Icon: 'Icon' }));
jest.mock('../src/ui/PrimaryButton', () => ({ PrimaryButton: 'PrimaryButton' }));
jest.mock('../src/features/auth/authError', () => ({ authErrorKey: () => 'error' }));
jest.mock('../src/features/account/api/accountApi', () => ({
  getMyProfile: (...args: unknown[]) => mockGetMyProfile(...args),
  updateMyProfile: (...args: unknown[]) => mockUpdateMyProfile(...args),
  updateUsername: (...args: unknown[]) => mockUpdateUsername(...args),
}));
jest.mock('../src/features/chats/media/mediaClient', () => ({
  pickChatPhoto: (...args: unknown[]) => mockPickChatPhoto(...args),
}));
jest.mock('../src/features/profile/api/profileAvatarApi', () => ({
  uploadProfileAvatar: (...args: unknown[]) => mockUploadProfileAvatar(...args),
}));

import { ProfileEditScreen } from '../src/features/profile/screens/ProfileEditScreen';

function settleAsyncWork(): Promise<void> {
  return new Promise(resolve => setTimeout(resolve, 0));
}

async function renderProfileEditScreen() {
  let component!: ReturnType<typeof create>;
  await act(async () => {
    component = create(<ProfileEditScreen />);
    await settleAsyncWork();
  });
  return component;
}

function button(component: ReturnType<typeof create>, label: string) {
  return component.root.findByProps({ accessibilityLabel: label });
}

function primaryButton(component: ReturnType<typeof create>, label: string) {
  const primary = component.root
    .findAllByType('PrimaryButton' as never)
    .find(item => item.props.label === label);

  if (!primary) {
    throw new Error(`Primary button ${label} was not found.`);
  }

  return primary;
}

beforeEach(() => {
  jest.clearAllMocks();
  mockGetMyProfile.mockResolvedValue(mockCurrentUploadedUser);
  mockUpdateMyProfile.mockResolvedValue(mockCurrentUploadedUser);
  mockUpdateSessionUser.mockResolvedValue(undefined);
  mockUpdateUsername.mockResolvedValue(mockCurrentUploadedUser);
});

test('keeps an existing uploaded avatar when saving other profile fields', async () => {
  const component = await renderProfileEditScreen();

  await act(async () => {
    await primaryButton(component, 'saveChanges').props.onPress();
  });

  expect(mockUpdateMyProfile).toHaveBeenCalledWith({
    displayName: 'Ara Chat',
    optionalPhone: null,
    phonePublic: false,
  });
  expect(mockUploadProfileAvatar).not.toHaveBeenCalled();

  await act(async () => {
    component.unmount();
  });
});

test('keeps the current uploaded avatar when the gallery selection is canceled', async () => {
  mockPickChatPhoto.mockResolvedValue(null);
  const component = await renderProfileEditScreen();

  await act(async () => {
    button(component, 'profileAvatarChoose').props.onPress();
    await settleAsyncWork();
  });

  expect(component.root.findByType('Image' as never).props.source).toEqual({
    uri: `https://api.example.test${uploadedAvatarRef}`,
  });

  await act(async () => {
    await primaryButton(component, 'saveChanges').props.onPress();
  });

  expect(mockUpdateMyProfile).toHaveBeenCalledWith({
    displayName: 'Ara Chat',
    optionalPhone: null,
    phonePublic: false,
  });

  await act(async () => {
    component.unmount();
  });
});

test('attaches a selected built-in avatar without uploading a file', async () => {
  const component = await renderProfileEditScreen();

  act(() => {
    button(component, 'editAvatar animal-02').props.onPress();
  });
  await act(async () => {
    await primaryButton(component, 'saveChanges').props.onPress();
  });

  expect(mockUpdateMyProfile).toHaveBeenCalledWith({
    avatar: { type: 'built_in', ref: 'animal-02' },
    displayName: 'Ara Chat',
    optionalPhone: null,
    phonePublic: false,
  });
  expect(mockUploadProfileAvatar).not.toHaveBeenCalled();

  await act(async () => {
    component.unmount();
  });
});

test('uploads a chosen local image before attaching it to the profile', async () => {
  const pickedAvatar = {
    uri: 'file:///private/avatar.png',
    name: 'avatar.png',
    mimeType: 'image/png',
    sizeBytes: 4096,
  };
  const updatedUser = { ...mockCurrentUploadedUser, avatarRef: uploadedAvatarRef };
  mockPickChatPhoto.mockResolvedValue(pickedAvatar);
  mockUploadProfileAvatar.mockResolvedValue(uploadedAvatarRef);
  mockUpdateMyProfile.mockResolvedValue(updatedUser);

  const component = await renderProfileEditScreen();
  await act(async () => {
    button(component, 'profileAvatarChoose').props.onPress();
    await settleAsyncWork();
  });

  expect(component.root.findByType('Image' as never).props.source).toEqual({ uri: pickedAvatar.uri });

  await act(async () => {
    await primaryButton(component, 'saveChanges').props.onPress();
  });

  expect(mockUploadProfileAvatar).toHaveBeenCalledWith(pickedAvatar);
  expect(mockUpdateMyProfile).toHaveBeenCalledWith({
    avatar: { type: 'uploaded', ref: uploadedAvatarRef },
    displayName: 'Ara Chat',
    optionalPhone: null,
    phonePublic: false,
  });
  expect(mockUploadProfileAvatar.mock.invocationCallOrder[0]).toBeLessThan(
    mockUpdateMyProfile.mock.invocationCallOrder[0],
  );
  expect(mockUpdateSessionUser).toHaveBeenCalledWith(updatedUser);

  await act(async () => {
    component.unmount();
  });
});
