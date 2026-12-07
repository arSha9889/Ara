import { useNavigation } from '@react-navigation/native';
import type { NativeStackNavigationProp } from '@react-navigation/native-stack';
import { useEffect, useState } from 'react';
import { Image, Pressable, StyleSheet, Text, View } from 'react-native';

import type { RootStackParamList } from '../../../navigation/AppNavigator';
import { useSession } from '../../auth/session/useSession';
import { useI18n } from '../../../localization/I18nProvider';
import { spacing, type AppColors } from '../../../theme/theme';
import { useTheme, useThemedStyles } from '../../../theme/ThemeProvider';
import { AppScreen } from '../../../ui/AppScreen';
import { Icon } from '../../../ui/Icon';
import { avatarEmoji, uploadedAvatarUrl } from '../avatar';

function firstLetter(value: string): string {
  return value.trim().charAt(0).toUpperCase() || 'A';
}

export function ProfileScreen() {
  const { session } = useSession();
  const { t } = useI18n();
  const { colors, sharedStyles } = useTheme();
  const styles = useThemedStyles(createStyles);
  const navigation = useNavigation<NativeStackNavigationProp<RootStackParamList>>();
  const user = session?.user;
  const name = user?.displayName || user?.username || t('profileFallback');
  const imageUrl = uploadedAvatarUrl(user?.avatarType, user?.avatarRef);
  const [imageUnavailable, setImageUnavailable] = useState(false);
  const avatar = user?.avatarType === 'built_in' ? avatarEmoji(user.avatarRef) : null;

  useEffect(() => {
    setImageUnavailable(false);
  }, [imageUrl]);

  return (
    <AppScreen>
      <Text style={sharedStyles.eyebrow}>{t('account')}</Text>
      <Text style={sharedStyles.title}>{t('profile')}</Text>

      <View style={[sharedStyles.elevatedCard, styles.profileCard]}>
        <View accessibilityLabel={`${t('profile')} ${name}`} style={styles.avatar}>
          {imageUrl && !imageUnavailable ? (
            <Image
              onError={() => setImageUnavailable(true)}
              source={{ uri: imageUrl }}
              style={styles.avatarImage}
            />
          ) : (
            <Text style={avatar ? styles.avatarEmoji : styles.avatarLetter}>{avatar ?? firstLetter(name)}</Text>
          )}
        </View>
        <Text style={styles.name}>{name}</Text>
        {user?.username ? <Text style={styles.username}>@{user.username}</Text> : null}
        {user?.email ? <Text style={styles.email}>{user.email}</Text> : null}
        <Pressable
          accessibilityLabel={t('editProfile')}
          accessibilityRole="button"
          hitSlop={4}
          onPress={() => navigation.navigate('ProfileEdit')}
          style={({ pressed }) => [styles.editButton, pressed && styles.editButtonPressed]}
        >
          <Icon color={colors.onAccent} name="compose" size={20} />
          <Text style={styles.editLabel}>{t('editProfile')}</Text>
        </Pressable>
      </View>

      <View style={[sharedStyles.glassCard, styles.identifierCard]}>
        <Text style={styles.identifierLabel}>{t('arachatId')}</Text>
        <Text selectable style={styles.identifier}>
          {formatNexusId(user?.nexusId)}
        </Text>
        <Text style={styles.identifierHint}>{t('arachatIdHint')}</Text>
      </View>
    </AppScreen>
  );
}

function formatNexusId(value?: string): string {
  return value ? value.replace(/(.{4})/g, '$1 ').trim() : '—';
}

function createStyles(colors: AppColors) {
  return StyleSheet.create({
  profileCard: {
    alignItems: 'center',
    marginTop: spacing.lg,
    padding: spacing.lg,
  },
  avatar: {
    alignItems: 'center',
    backgroundColor: colors.avatar,
    borderColor: colors.avatarBorder,
    borderRadius: 44,
    borderWidth: 1,
    height: 88,
    justifyContent: 'center',
    width: 88,
  },
  avatarImage: {
    borderRadius: 44,
    height: '100%',
    width: '100%',
  },
  avatarLetter: {
    color: colors.text,
    fontSize: 34,
    fontWeight: '700',
  },
  avatarEmoji: {
    fontSize: 40,
  },
  name: {
    color: colors.text,
    fontSize: 23,
    fontWeight: '700',
    marginTop: spacing.md,
  },
  username: {
    color: colors.primary,
    fontSize: 16,
    marginTop: 4,
  },
  email: {
    color: colors.textMuted,
    fontSize: 14,
    marginTop: spacing.xs,
  },
  editLabel: {
    color: colors.onAccent,
    fontSize: 14,
    fontWeight: '700',
  },
  editButton: {
    alignItems: 'center',
    backgroundColor: colors.primaryStrong,
    borderRadius: 24,
    flexDirection: 'row',
    gap: spacing.xs,
    justifyContent: 'center',
    marginTop: spacing.lg,
    minHeight: 48,
    paddingHorizontal: spacing.md,
  },
  editButtonPressed: {
    backgroundColor: colors.primaryPressed,
  },
  identifierCard: {
    marginTop: spacing.md,
    padding: spacing.lg,
  },
  identifierLabel: {
    color: colors.textFaint,
    fontSize: 13,
    fontWeight: '600',
    textTransform: 'uppercase',
  },
  identifier: {
    color: colors.text,
    fontSize: 22,
    fontVariant: ['tabular-nums'],
    fontWeight: '700',
    letterSpacing: 1.1,
    marginTop: spacing.xs,
  },
  identifierHint: {
    color: colors.textMuted,
    fontSize: 14,
    lineHeight: 20,
    marginTop: spacing.sm,
  },
  });
}
