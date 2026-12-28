import { useState } from 'react';
import { Image, Pressable, ScrollView, StyleSheet, Text, View } from 'react-native';

import type { TranslationKey } from '../../../localization/messages';
import { radii, spacing, type AppColors } from '../../../theme/theme';
import { useThemedStyles } from '../../../theme/ThemeProvider';
import { AnimatedBottomSheet } from '../../../ui/AnimatedBottomSheet';
import { IconButton } from '../../../ui/IconButton';
import { STICKERS, type StickerCategory } from '../stickers';

interface StickerPickerProps {
  isSending: boolean;
  onClose(): void;
  onSelect(stickerId: string): Promise<boolean>;
  t(key: TranslationKey): string;
  visible: boolean;
}

const categories: readonly { id: StickerCategory; labelKey: TranslationKey }[] = [
  { id: 'main', labelKey: 'stickerCategoryMain' },
  { id: 'games', labelKey: 'stickerCategoryGames' },
  { id: 'newYear', labelKey: 'stickerCategoryNewYear' },
];

export function StickerPicker({ isSending, onClose, onSelect, t, visible }: StickerPickerProps) {
  const styles = useThemedStyles(createStyles);
  const [category, setCategory] = useState<StickerCategory>('main');
  const visibleStickers = STICKERS.filter(sticker => sticker.category === category);

  async function selectSticker(stickerId: string): Promise<void> {
    if (isSending) {
      return;
    }

    if (await onSelect(stickerId)) {
      onClose();
    }
  }

  return (
    <AnimatedBottomSheet
      accessibilityLabel={t('closeStickers')}
      disabled={isSending}
      onClose={onClose}
      sheetStyle={styles.sheet}
      visible={visible}
    >
      <View style={styles.header}>
        <View style={styles.headingCopy}>
          <Text style={styles.title}>{t('stickers')}</Text>
          <Text style={styles.description}>{t('stickerPickerDescription')}</Text>
        </View>
        <IconButton accessibilityLabel={t('closeStickers')} disabled={isSending} icon="close" onPress={onClose} />
      </View>
      <View accessibilityRole="tablist" style={styles.categoryTabs}>
        {categories.map(item => {
          const selected = category === item.id;
          return (
            <Pressable
              accessibilityLabel={t(item.labelKey)}
              accessibilityRole="tab"
              accessibilityState={{ selected }}
              key={item.id}
              onPress={() => setCategory(item.id)}
              style={({ pressed }) => [
                styles.categoryTab,
                selected && styles.categoryTabSelected,
                pressed && styles.categoryTabPressed,
              ]}
            >
              <Text style={[styles.categoryTabLabel, selected && styles.categoryTabLabelSelected]}>{t(item.labelKey)}</Text>
            </Pressable>
          );
        })}
      </View>
      <ScrollView contentContainerStyle={styles.grid} showsVerticalScrollIndicator={false}>
        {visibleStickers.map(sticker => (
          <Pressable
            accessibilityLabel={t('sendSticker').replace('{name}', t(sticker.nameKey))}
            accessibilityRole="button"
            accessibilityState={{ disabled: isSending }}
            disabled={isSending}
            key={sticker.id}
            onPress={() => { selectSticker(sticker.id).catch(() => undefined); }}
            style={({ pressed }) => [styles.stickerButton, pressed && !isSending && styles.stickerButtonPressed]}
          >
            <Image accessible={false} source={sticker.image} style={styles.sticker} />
          </Pressable>
        ))}
      </ScrollView>
    </AnimatedBottomSheet>
  );
}

function createStyles(colors: AppColors) {
  return StyleSheet.create({
    sheet: { gap: spacing.sm, maxHeight: '84%' },
    header: { alignItems: 'flex-start', flexDirection: 'row', gap: spacing.sm },
    headingCopy: { flex: 1, minWidth: 0 },
    title: { color: colors.text, fontSize: 19, fontWeight: '600' },
    description: { color: colors.textMuted, fontSize: 13, lineHeight: 18, marginTop: 2 },
    categoryTabs: { flexDirection: 'row', flexWrap: 'wrap', gap: spacing.xs },
    categoryTab: {
      alignItems: 'center',
      borderColor: colors.borderSubtle,
      borderRadius: radii.control,
      borderWidth: StyleSheet.hairlineWidth,
      justifyContent: 'center',
      minHeight: 48,
      paddingHorizontal: spacing.sm,
    },
    categoryTabSelected: { backgroundColor: colors.accentSubtle, borderColor: colors.accent },
    categoryTabPressed: { backgroundColor: colors.surfacePressed },
    categoryTabLabel: { color: colors.textMuted, fontSize: 14, fontWeight: '600' },
    categoryTabLabelSelected: { color: colors.accent },
    grid: { flexDirection: 'row', flexWrap: 'wrap', gap: spacing.xs, paddingBottom: spacing.xs },
    stickerButton: {
      alignItems: 'center',
      borderColor: colors.borderSubtle,
      borderRadius: radii.control,
      borderWidth: StyleSheet.hairlineWidth,
      height: 96,
      justifyContent: 'center',
      overflow: 'hidden',
      width: '30.8%',
    },
    stickerButtonPressed: { backgroundColor: colors.surfacePressed, opacity: 0.82 },
    sticker: { height: '100%', resizeMode: 'contain', width: '100%' },
  });
}
