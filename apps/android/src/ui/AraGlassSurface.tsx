import type { PropsWithChildren } from 'react';
import { StyleSheet, View, type StyleProp, type ViewStyle } from 'react-native';

import type { AppColors } from '../theme/theme';
import { useThemedStyles } from '../theme/ThemeProvider';

interface AraGlassSurfaceProps extends PropsWithChildren {
  style?: StyleProp<ViewStyle>;
  variant?: 'bubble' | 'chrome' | 'media' | 'sheet';
}

export function AraGlassSurface({ children, style, variant = 'chrome' }: AraGlassSurfaceProps) {
  const styles = useThemedStyles(createStyles);
  return <View style={[styles.surface, styles[variant], style]}>{children}</View>;
}

function createStyles(colors: AppColors) {
  return StyleSheet.create({
    surface: {
      backgroundColor: colors.glass,
      borderColor: colors.glassBorder,
      borderWidth: StyleSheet.hairlineWidth,
      elevation: 0,
    },
    chrome: {},
    bubble: {
      backgroundColor: colors.accentSubtle,
      borderColor: colors.borderInteractive,
      borderRadius: 12,
    },
    media: {
      backgroundColor: colors.mediaOverlay,
      borderColor: colors.mediaOverlayBorder,
    },
    sheet: {},
  });
}
