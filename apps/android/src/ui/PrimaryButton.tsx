import { Pressable, StyleSheet, Text, type GestureResponderEvent } from 'react-native';

import { radii, type AppColors } from '../theme/theme';
import { useTheme, useThemedStyles } from '../theme/ThemeProvider';

interface PrimaryButtonProps {
  label: string;
  onPress(event: GestureResponderEvent): void;
  disabled?: boolean;
  accessibilityHint?: string;
}

export function PrimaryButton({
  label,
  onPress,
  disabled = false,
  accessibilityHint,
}: PrimaryButtonProps) {
  const { colors, palette } = useTheme();
  const styles = useThemedStyles(createStyles);

  return (
    <Pressable
      accessibilityHint={accessibilityHint}
      accessibilityRole="button"
      accessibilityState={{ disabled }}
      android_ripple={{ color: colors.onAccentSubtle }}
      disabled={disabled}
      onPress={onPress}
      style={({ pressed }) => [
        styles.button,
        palette === 'newYear' && styles.newYearButton,
        disabled && styles.disabled,
        pressed && !disabled && styles.pressed,
      ]}
    >
      <Text style={styles.label}>{label}</Text>
    </Pressable>
  );
}

function createStyles(colors: AppColors) {
  return StyleSheet.create({
    button: {
      alignItems: 'center',
      backgroundColor: colors.accent,
      borderRadius: radii.control,
      justifyContent: 'center',
      minHeight: 48,
      paddingHorizontal: 20,
  },
  disabled: {
    backgroundColor: colors.accentDisabled,
  },
  pressed: {
    backgroundColor: colors.accentPressed,
  },
  newYearButton: {
    borderColor: colors.borderInteractive,
    borderWidth: StyleSheet.hairlineWidth,
  },
  label: {
      color: colors.onAccent,
      fontSize: 16,
      fontWeight: '600',
  },
  });
}
