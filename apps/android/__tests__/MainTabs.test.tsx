import type { BottomTabBarProps } from '@react-navigation/bottom-tabs';
import { act, create } from 'react-test-renderer';

const mockNavigate = jest.fn();
const mockEmit = jest.fn(() => ({ defaultPrevented: false }));
let mockPalette = 'green';

jest.mock('react-native', () => {
  return {
    Pressable: 'Pressable',
    StyleSheet: {
      create: <T extends object>(styles: T) => styles,
      hairlineWidth: 1,
    },
    Text: 'Text',
    View: 'View',
  };
});

jest.mock('@react-navigation/bottom-tabs', () => ({
  createBottomTabNavigator: () => ({ Navigator: 'BottomTabNavigator', Screen: 'BottomTabScreen' }),
}));

jest.mock('react-native-safe-area-context', () => ({
  useSafeAreaInsets: () => ({ bottom: 24 }),
}));

jest.mock('../src/features/calls/screens/CallsScreen', () => ({ CallsScreen: 'CallsScreen' }));
jest.mock('../src/features/chats/screens/ChatsScreen', () => ({ ChatsScreen: 'ChatsScreen' }));
jest.mock('../src/features/profile/screens/ProfileScreen', () => ({ ProfileScreen: 'ProfileScreen' }));
jest.mock('../src/features/search/screens/SearchScreen', () => ({ SearchScreen: 'SearchScreen' }));
jest.mock('../src/features/settings/screens/SettingsScreen', () => ({ SettingsScreen: 'SettingsScreen' }));
jest.mock('../src/localization/I18nProvider', () => ({ useI18n: () => ({ t: (key: string) => key }) }));
jest.mock('../src/theme/ThemeProvider', () => {
  const colors = {
    accent: '#00D66B',
    accentSubtle: 'rgba(0, 214, 107, 0.16)',
    borderInteractive: '#297A50',
    divider: '#123F29',
    glass: 'rgba(7, 31, 20, 0.88)',
    glassBorder: '#205F3D',
    glassStrong: '#0A2518',
    mediaOverlay: 'rgba(2, 20, 12, 0.86)',
    mediaOverlayBorder: 'rgba(199, 255, 221, 0.15)',
    shadow: 'rgba(0, 0, 0, 0.52)',
    surface: '#092218',
    surfacePressed: '#123A26',
    textFaint: '#7EA58B',
  };

  return {
    useTheme: () => ({ colors, palette: mockPalette }),
    useThemedStyles: (createStyles: (themeColors: typeof colors) => object) => createStyles(colors),
  };
});
jest.mock('../src/ui/Icon', () => ({ Icon: 'Icon' }));
jest.mock('../src/ui/InterfaceIcon', () => ({ InterfaceIcon: 'InterfaceIcon' }));

import { AraTabBar } from '../src/navigation/MainTabs';

const tabLabels = ['Чаты', 'Звонки', 'Контакты', 'Профиль', 'Настройки'];
const routeNames = ['Chats', 'Calls', 'Search', 'Profile', 'Settings'];

function tabBarProps(selectedIndex = 0): BottomTabBarProps {
  const routes = routeNames.map(name => ({ key: `${name}-key`, name }));

  return {
    descriptors: Object.fromEntries(
      routes.map((route, index) => [route.key, { options: { title: tabLabels[index] } }]),
    ),
    navigation: {
      emit: mockEmit,
      navigate: mockNavigate,
    },
    state: {
      index: selectedIndex,
      routes,
    },
  } as unknown as BottomTabBarProps;
}

beforeEach(() => {
  mockEmit.mockClear();
  mockNavigate.mockClear();
  mockPalette = 'green';
});

test('renders labelled tabs with accessible names and a calm selected state', async () => {
  let component!: ReturnType<typeof create>;
  await act(async () => {
    component = create(<AraTabBar {...tabBarProps(2)} />);
    await Promise.resolve();
  });

  const tabs = component.root.findAllByType('Pressable' as never);
  expect(tabs).toHaveLength(5);
  expect(tabs.map(tab => tab.props.accessibilityLabel)).toEqual(tabLabels);
  expect(tabs.map(tab => tab.props.accessibilityState)).toEqual([
    { selected: false },
    { selected: false },
    { selected: true },
    { selected: false },
    { selected: false },
  ]);
  expect(component.root.findAllByType('Text' as never).map(tab => tab.props.children)).toEqual(tabLabels);

  const tabStyle = tabs[0].props.style({ pressed: false });
  expect(tabStyle[0]).toMatchObject({ minHeight: 56 });

  const selectedStyle = tabs[2].props.style({ pressed: false });
  expect(selectedStyle).toEqual(expect.arrayContaining([expect.objectContaining({ backgroundColor: 'rgba(0, 214, 107, 0.16)' })]));

  await act(async () => {
    component.unmount();
  });
});

test('keeps the existing navigation event flow for an unselected tab', async () => {
  let component!: ReturnType<typeof create>;
  await act(async () => {
    component = create(<AraTabBar {...tabBarProps(0)} />);
    await Promise.resolve();
  });

  act(() => {
    component.root.findAllByType('Pressable' as never)[1].props.onPress();
  });

  expect(mockEmit).toHaveBeenCalledWith({ canPreventDefault: true, target: 'Calls-key', type: 'tabPress' });
  expect(mockNavigate).toHaveBeenCalledWith('Calls', undefined);

  await act(async () => {
    component.unmount();
  });
});

test('keeps all tab controls above the New Year bar surface', async () => {
  mockPalette = 'newYear';
  let component!: ReturnType<typeof create>;
  await act(async () => {
    component = create(<AraTabBar {...tabBarProps(0)} />);
    await Promise.resolve();
  });

  const tabs = component.root.findAllByType('Pressable' as never);
  expect(tabs).toHaveLength(5);
  expect(component.root.findAllByType('Text' as never).map(tab => tab.props.children)).toEqual(tabLabels);
  tabs.forEach(tab => {
    expect(tab.props.style({ pressed: false })).toEqual(expect.arrayContaining([
      expect.objectContaining({ zIndex: 1 }),
    ]));
  });
  tabs.slice(1).forEach(tab => {
    expect(tab.props.style({ pressed: false })).toEqual(expect.arrayContaining([
      expect.objectContaining({
        backgroundColor: 'transparent',
        borderColor: 'transparent',
        borderWidth: 1,
        opacity: 1,
      }),
    ]));
  });
  expect(tabs[0].props.accessibilityState).toEqual({ selected: true });
  expect(tabs[0].props.style({ pressed: false })).toEqual(expect.arrayContaining([
    expect.objectContaining({
      backgroundColor: 'rgba(48, 113, 82, 0.82)',
      borderColor: '#297A50',
      borderWidth: 1,
    }),
  ]));

  await act(async () => {
    component.unmount();
  });
});
