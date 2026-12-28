import { createBottomTabNavigator, type BottomTabBarProps } from '@react-navigation/bottom-tabs';
import { Pressable, StyleSheet, Text, View } from 'react-native';
import { useSafeAreaInsets } from 'react-native-safe-area-context';

import { CallsScreen } from '../features/calls/screens/CallsScreen';
import { ChatsScreen } from '../features/chats/screens/ChatsScreen';
import { ProfileScreen } from '../features/profile/screens/ProfileScreen';
import { SearchScreen } from '../features/search/screens/SearchScreen';
import { SettingsScreen } from '../features/settings/screens/SettingsScreen';
import { useI18n } from '../localization/I18nProvider';
import { radii, spacing, type AppColors } from '../theme/theme';
import { useTheme, useThemedStyles } from '../theme/ThemeProvider';
import { Icon, type IconName } from '../ui/Icon';
import { InterfaceIcon } from '../ui/InterfaceIcon';

export type MainTabParamList = {
  Chats: undefined;
  Calls: undefined;
  Search: { mode?: 'call'; profileUsername?: string; profileLinkId?: string } | undefined;
  Profile: undefined;
  Settings: undefined;
};

const Tab = createBottomTabNavigator<MainTabParamList>();

const tabIcons: Record<keyof MainTabParamList, IconName> = {
  Chats: 'chats',
  Calls: 'call',
  Search: 'search',
  Profile: 'profile',
  Settings: 'settings',
};

function renderAraTabBar(props: BottomTabBarProps) {
  return <AraTabBar {...props} />;
}

export function MainTabs() {
  const { t } = useI18n();
  const { colors } = useTheme();

  return (
    <Tab.Navigator
      screenOptions={{
        headerShown: false,
        sceneStyle: { backgroundColor: colors.canvas },
      }}
      tabBar={renderAraTabBar}
      >
      <Tab.Screen component={ChatsScreen} name="Chats" options={{ title: t('chats') }} />
      <Tab.Screen component={CallsScreen} name="Calls" options={{ title: t('calls') }} />
      <Tab.Screen component={SearchScreen} name="Search" options={{ title: t('contacts') }} />
      <Tab.Screen component={ProfileScreen} name="Profile" options={{ title: t('profile') }} />
      <Tab.Screen component={SettingsScreen} name="Settings" options={{ title: t('settings') }} />
    </Tab.Navigator>
  );
}

export function AraTabBar({ descriptors, navigation, state }: BottomTabBarProps) {
  const insets = useSafeAreaInsets();
  const { palette } = useTheme();
  const styles = useThemedStyles(createStyles);

  return (
    <View style={[styles.bar, palette === 'newYear' && styles.barNewYear, { paddingBottom: Math.max(insets.bottom, spacing.xs) }]}>
      {state.routes.map((route, index) => {
        const selected = state.index === index;
        const options = descriptors[route.key].options;
        const label = typeof options.title === 'string' ? options.title : route.name;

        return (
          <AraTabBarItem
            icon={tabIcons[route.name as keyof MainTabParamList]}
            key={route.key}
            label={label}
            onPress={() => {
              const event = navigation.emit({ canPreventDefault: true, target: route.key, type: 'tabPress' });
              if (!selected && !event.defaultPrevented) {
                navigation.navigate(route.name, route.params);
              }
            }}
            selected={selected}
            seasonal={palette === 'newYear'}
          />
        );
      })}
    </View>
  );
}

function AraTabBarItem({ icon, label, onPress, selected, seasonal }: {
  icon: IconName;
  label: string;
  onPress(): void;
  selected: boolean;
  seasonal: boolean;
}) {
  const { colors } = useTheme();
  const styles = useThemedStyles(createStyles);

  return (
    <Pressable
      accessibilityLabel={label}
      accessibilityRole="tab"
      accessibilityState={{ selected }}
      onPress={onPress}
      style={({ pressed }) => [
        styles.item,
        seasonal && styles.itemNewYearInactive,
        selected && styles.itemSelected,
        selected && seasonal && styles.itemSelectedNewYear,
        pressed && styles.itemPressed,
      ]}
    >
      <View style={styles.itemContent}>
        {icon === 'settings' ? (
          <InterfaceIcon color={selected ? colors.accent : colors.textFaint} name="settings" size={20} />
        ) : (
          <Icon color={selected ? colors.accent : colors.textFaint} name={icon} size={20} />
        )}
      </View>
      <Text numberOfLines={1} style={[styles.label, selected && styles.labelSelected]}>{label}</Text>
    </Pressable>
  );
}

function createStyles(colors: AppColors) {
  return StyleSheet.create({
    bar: {
      alignItems: 'center',
      backgroundColor: colors.surface,
      borderTopColor: colors.divider,
      borderTopWidth: StyleSheet.hairlineWidth,
      flexDirection: 'row',
      minHeight: 68,
      paddingHorizontal: spacing.xs,
      paddingTop: spacing.xs,
      position: 'relative',
    },
    barNewYear: {
      backgroundColor: '#182126',
      borderTopColor: colors.borderInteractive,
      borderTopWidth: StyleSheet.hairlineWidth,
    },
    item: {
      alignItems: 'center',
      borderRadius: radii.compact,
      flex: 1,
      gap: 2,
      justifyContent: 'center',
      minHeight: 56,
      overflow: 'hidden',
      paddingHorizontal: 4,
      zIndex: 1,
    },
    itemContent: {
      alignItems: 'center',
      height: 24,
      justifyContent: 'center',
      width: 24,
    },
    itemSelected: {
      backgroundColor: colors.accentSubtle,
    },
    itemNewYearInactive: {
      backgroundColor: 'transparent',
      borderColor: 'transparent',
      borderWidth: 1,
      marginHorizontal: 1,
      opacity: 1,
    },
    itemSelectedNewYear: {
      backgroundColor: 'rgba(48, 113, 82, 0.82)',
      borderColor: colors.borderInteractive,
      borderWidth: 1,
      marginHorizontal: 1,
    },
    itemPressed: { backgroundColor: colors.surfacePressed },
    label: {
      color: colors.textFaint,
      fontSize: 10,
      fontWeight: '500',
    },
    labelSelected: {
      color: colors.accent,
      fontWeight: '600',
    },
  });
}
