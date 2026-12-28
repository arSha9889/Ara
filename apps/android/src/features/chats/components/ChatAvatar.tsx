import { useEffect, useState } from 'react';
import { Image, StyleSheet, Text, View } from 'react-native';

import { avatarEmoji, uploadedAvatarUrl } from '../../profile/avatar';
import type { AppColors } from '../../../theme/theme';
import { useTheme, useThemedStyles } from '../../../theme/ThemeProvider';
import { NewYearAvatarHat } from '../../../ui/NewYearDecor';

interface ChatAvatarProps {
  avatarRef?: string | null;
  avatarType?: string | null;
  isOnline?: boolean;
  highlighted?: boolean;
  label: string;
  size: 'small' | 'regular' | 'large';
}

export function ChatAvatar({
  avatarRef,
  avatarType,
  isOnline = false,
  highlighted = false,
  label,
  size,
}: ChatAvatarProps) {
  const { palette } = useTheme();
  const styles = useThemedStyles(createStyles);
  const imageUrl = uploadedAvatarUrl(avatarType, avatarRef);
  const [imageUnavailable, setImageUnavailable] = useState(false);
  const emoji = avatarType === 'built_in' ? avatarEmoji(avatarRef ?? undefined) : null;

  useEffect(() => {
    setImageUnavailable(false);
  }, [imageUrl]);

  const initials = label.trim().slice(0, 1).toUpperCase() || 'A';
  const hasImage = Boolean(imageUrl && !imageUnavailable);
  const hasBuiltInAnimalAvatar = avatarType === 'built_in' && Boolean(emoji);
  const sizeStyle =
    size === 'large' ? styles.large : size === 'regular' ? styles.regular : styles.small;
  const emojiStyle =
    size === 'large'
      ? styles.largeEmoji
      : size === 'regular'
        ? styles.regularEmoji
        : styles.smallEmoji;
  const labelStyle =
    size === 'large'
      ? styles.largeLabel
      : size === 'regular'
        ? styles.regularLabel
        : styles.smallLabel;

  return (
    <View
      accessibilityElementsHidden
      style={[
        styles.avatar,
        sizeStyle,
        palette === 'newYear' && size === 'regular' && styles.newYearRegular,
        highlighted && styles.highlighted,
      ]}
    >
      {hasImage && imageUrl ? (
        <Image onError={() => setImageUnavailable(true)} source={{ uri: imageUrl }} style={styles.image} />
      ) : (
        <Text style={emoji ? emojiStyle : labelStyle}>{emoji ?? initials}</Text>
      )}
      {palette === 'newYear' && size === 'regular' && hasBuiltInAnimalAvatar ? <NewYearAvatarHat /> : null}
      {isOnline ? <View style={styles.onlineDot} /> : null}
    </View>
  );
}

function createStyles(colors: AppColors) {
  return StyleSheet.create({
  avatar: {
    alignItems: 'center',
    backgroundColor: colors.surfaceRaised,
    borderColor: colors.borderSubtle,
    borderWidth: StyleSheet.hairlineWidth,
    justifyContent: 'center',
    position: 'relative',
  },
  regular: {
    borderRadius: 24,
    height: 48,
    width: 48,
  },
  newYearRegular: {
    borderRadius: 30,
    height: 60,
    width: 60,
  },
  large: {
    borderRadius: 38,
    height: 76,
    width: 76,
  },
  small: {
    borderRadius: 16,
    height: 32,
    width: 32,
  },
  image: {
    borderRadius: 999,
    height: '100%',
    width: '100%',
  },
  regularEmoji: {
    fontSize: 24,
  },
  largeEmoji: {
    fontSize: 34,
  },
  smallEmoji: {
    fontSize: 18,
  },
  regularLabel: {
    color: colors.text,
    fontSize: 18,
    fontWeight: '700',
  },
  largeLabel: {
    color: colors.text,
    fontSize: 29,
    fontWeight: '700',
  },
  smallLabel: {
    color: colors.text,
    fontSize: 13,
    fontWeight: '700',
  },
  onlineDot: {
    backgroundColor: colors.success,
    borderColor: colors.surface,
    borderRadius: 6,
    borderWidth: 2,
    bottom: -1,
    height: 12,
    position: 'absolute',
    right: -1,
    width: 12,
  },
  highlighted: {
    borderColor: colors.borderInteractive,
    borderWidth: 1.5,
  },
  });
}
