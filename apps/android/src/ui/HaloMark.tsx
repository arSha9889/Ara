import { Image, StyleSheet, View } from 'react-native';

import type { AppColors } from '../theme/theme';
import { useThemedStyles } from '../theme/ThemeProvider';

interface HaloMarkProps {
  size?: number;
}

export function HaloMark({ size = 92 }: HaloMarkProps) {
  const styles = useThemedStyles(createStyles);

  return (
    <View style={[styles.container, { height: size, width: size }]}>
      <View
        style={[
          styles.logoFrame,
          {
            borderRadius: size * 0.24,
            height: size,
            width: size,
          },
        ]}
      >
        <Image
          accessible={false}
          source={require('../assets/arachat-parrot-icon.png')}
          style={[styles.logo, { borderRadius: size * 0.24, height: size, width: size }]}
        />
      </View>
    </View>
  );
}

function createStyles(_colors: AppColors) {
  return StyleSheet.create({
  container: {
    alignItems: 'center',
    justifyContent: 'center',
  },
    logoFrame: {
      overflow: 'hidden',
    },
  logo: { resizeMode: 'cover' },
  });
}
