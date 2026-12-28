import { act, create } from 'react-test-renderer';

let mockPalette = 'newYear';

jest.mock('react-native', () => ({
  Image: 'Image',
  StyleSheet: {
    absoluteFill: {},
    create: <T extends object>(styles: T) => styles,
    hairlineWidth: 1,
  },
  Text: 'Text',
  View: 'View',
}));

jest.mock('../src/features/profile/avatar', () => ({
  avatarEmoji: (avatarRef?: string) => avatarRef === 'animal-01' ? '🦊' : null,
  uploadedAvatarUrl: () => null,
}));

jest.mock('../src/theme/ThemeProvider', () => ({
  useTheme: () => ({ palette: mockPalette }),
  useThemedStyles: (createStyles: (colors: Record<string, string>) => object) =>
    createStyles({
      borderInteractive: '#B99E60',
      borderSubtle: '#2D3638',
      success: '#65C999',
      surface: '#181D20',
      surfaceRaised: '#1E2527',
      text: '#F5F7F4',
    }),
}));

jest.mock('../src/ui/NewYearDecor', () => ({ NewYearAvatarHat: 'NewYearAvatarHat' }));

import { ChatAvatar } from '../src/features/chats/components/ChatAvatar';

beforeEach(() => {
  mockPalette = 'newYear';
});

test('places the seasonal hat only on built-in animal avatars', async () => {
  let animalAvatar!: ReturnType<typeof create>;
  let uploadedAvatar!: ReturnType<typeof create>;

  await act(async () => {
    animalAvatar = create(
      <ChatAvatar avatarRef="animal-01" avatarType="built_in" label="Лиса" size="regular" />,
    );
    uploadedAvatar = create(
      <ChatAvatar avatarRef="/api/media/avatars/user" avatarType="uploaded" label="Пользователь" size="regular" />,
    );
  });

  expect(animalAvatar.root.findAllByType('NewYearAvatarHat' as never)).toHaveLength(1);
  expect(uploadedAvatar.root.findAllByType('NewYearAvatarHat' as never)).toHaveLength(0);

  await act(async () => {
    animalAvatar.unmount();
    uploadedAvatar.unmount();
  });
});
