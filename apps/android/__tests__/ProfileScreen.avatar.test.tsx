import { act, create } from 'react-test-renderer';

const mockNavigate = jest.fn();
const mockSessionUser = {
  id: 'user-1',
  nexusId: '1234567890123456',
  status: 'active',
  legalDocumentsCurrent: true,
  displayName: 'Ara Chat',
  username: 'arachat',
  avatarType: 'uploaded',
  avatarRef: '/api/media/avatars/0af0a8bd-9381-4778-95a8-82bf59b1ef2f',
};

jest.mock('react-native', () => ({
  Image: 'Image',
  NativeModules: { AppConfig: { apiBaseUrl: 'https://api.example.test' } },
  Pressable: 'Pressable',
  StyleSheet: { create: <T extends object>(styles: T) => styles, hairlineWidth: 1 },
  Text: 'Text',
  View: 'View',
}));

jest.mock('@react-navigation/native', () => ({
  useNavigation: () => ({ navigate: (...args: unknown[]) => mockNavigate(...args) }),
}));

jest.mock('../src/features/auth/session/useSession', () => ({
  useSession: () => ({ session: { user: mockSessionUser } }),
}));

jest.mock('../src/localization/I18nProvider', () => ({
  useI18n: () => ({ t: (key: string) => key }),
}));

jest.mock('../src/theme/ThemeProvider', () => ({
  useTheme: () => ({
    colors: { onAccent: '#fff' },
    sharedStyles: { elevatedCard: {}, eyebrow: {}, glassCard: {}, title: {} },
  }),
  useThemedStyles: (createStyles: (colors: Record<string, string>) => object) =>
    createStyles({
      avatar: '#eef',
      avatarBorder: '#ccd',
      onAccent: '#fff',
      primary: '#55d',
      primaryPressed: '#44c',
      primaryStrong: '#44c',
      text: '#111',
      textFaint: '#777',
      textMuted: '#555',
    }),
}));

jest.mock('../src/ui/AppScreen', () => ({ AppScreen: 'AppScreen' }));
jest.mock('../src/ui/Icon', () => ({ Icon: 'Icon' }));

import { ProfileScreen } from '../src/features/profile/screens/ProfileScreen';

beforeEach(() => {
  mockNavigate.mockReset();
});

test('renders an uploaded profile image and falls back to the initial when it cannot be loaded', () => {
  let component!: ReturnType<typeof create>;
  act(() => {
    component = create(<ProfileScreen />);
  });

  const image = component.root.findByType('Image' as never);
  expect(image.props.source).toEqual({
    uri: 'https://api.example.test/api/media/avatars/0af0a8bd-9381-4778-95a8-82bf59b1ef2f',
  });

  act(() => {
    image.props.onError();
  });

  expect(
    component.root
      .findAllByType('Text' as never)
      .some(item => item.children.length === 1 && item.children[0] === 'A'),
  ).toBe(true);
});
