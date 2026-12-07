import { StyleSheet, Text, View } from 'react-native';

import { spacing, type AppColors } from '../../../theme/theme';
import { useThemedStyles } from '../../../theme/ThemeProvider';

interface ChatDateSeparatorProps {
  label: string;
}

export function ChatDateSeparator({ label }: ChatDateSeparatorProps) {
  const styles = useThemedStyles(createStyles);

  return (
    <View style={styles.container}>
      <Text style={styles.label}>{label}</Text>
    </View>
  );
}

function createStyles(colors: AppColors) {
  return StyleSheet.create({
    container: {
      alignSelf: 'center',
      backgroundColor: colors.glassStrong,
      borderColor: colors.glassBorder,
      borderRadius: 999,
      borderWidth: StyleSheet.hairlineWidth,
      paddingHorizontal: spacing.sm,
      paddingVertical: 5,
    },
    label: {
      color: colors.textMuted,
      fontSize: 12,
      fontWeight: '700',
    },
  });
}
