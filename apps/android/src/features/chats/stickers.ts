import type { ImageSourcePropType } from 'react-native';

import type { TranslationKey } from '../../localization/messages';

export type StickerCategory = 'main' | 'games' | 'newYear';

export interface ChatSticker {
  category: StickerCategory;
  id: string;
  image: ImageSourcePropType;
  nameKey: TranslationKey;
}

export const STICKERS: readonly ChatSticker[] = [
  { id: 'ara-alt', category: 'main', image: require('../../assets/stickers/ara-alt.jpeg'), nameKey: 'stickerAlt' },
  { id: 'ara-solidity', category: 'main', image: require('../../assets/stickers/ara-solidity.jpeg'), nameKey: 'stickerSolidity' },
  { id: 'ara-school-holiday', category: 'main', image: require('../../assets/stickers/ara-school-holiday.jpeg'), nameKey: 'stickerSchoolHoliday' },
  { id: 'ara-aksakal-approves', category: 'main', image: require('../../assets/stickers/ara-aksakal-approves.jpeg'), nameKey: 'stickerAksakalApproves' },
  { id: 'ara-sigma', category: 'main', image: require('../../assets/stickers/ara-sigma.jpeg'), nameKey: 'stickerSigma' },
  { id: 'ara-our-elephant', category: 'main', image: require('../../assets/stickers/ara-our-elephant.jpeg'), nameKey: 'stickerOurElephant' },
  { id: 'ara-civilization', category: 'main', image: require('../../assets/stickers/ara-civilization.jpeg'), nameKey: 'stickerCivilization' },
  { id: 'ara-sakhavud', category: 'main', image: require('../../assets/stickers/ara-sakhavud.jpeg'), nameKey: 'stickerSakhavud' },
  { id: 'ara-salam-relatives', category: 'main', image: require('../../assets/stickers/ara-salam-relatives.jpeg'), nameKey: 'stickerSalamRelatives' },
  { id: 'ara-rahmet', category: 'main', image: require('../../assets/stickers/ara-rahmet.jpeg'), nameKey: 'stickerRahmet' },
  { id: 'ara-tea', category: 'main', image: require('../../assets/stickers/ara-tea.jpeg'), nameKey: 'stickerTea' },
  { id: 'ara-on-air', category: 'main', image: require('../../assets/stickers/ara-on-air.jpeg'), nameKey: 'stickerOnAir' },
  { id: 'ara-pure-vibe', category: 'main', image: require('../../assets/stickers/ara-pure-vibe.jpeg'), nameKey: 'stickerPureVibe' },
  { id: 'ara-missed-train', category: 'main', image: require('../../assets/stickers/ara-missed-train.jpeg'), nameKey: 'stickerMissedTrain' },
  { id: 'ara-game-time', category: 'games', image: require('../../assets/stickers/ara-game-time.png'), nameKey: 'stickerGameTime' },
  { id: 'ara-new-year-seal', category: 'newYear', image: require('../../assets/stickers/ara-new-year-seal.png'), nameKey: 'stickerNewYearSeal' },
  { id: 'ara-new-year-greetings', category: 'newYear', image: require('../../assets/stickers/ara-new-year-greetings.png'), nameKey: 'stickerNewYearGreetings' },
  { id: 'ara-new-year-sleep', category: 'newYear', image: require('../../assets/stickers/ara-new-year-sleep.png'), nameKey: 'stickerNewYearSleep' },
];

const stickersById = new Map(STICKERS.map(sticker => [sticker.id, sticker]));

export function stickerById(id: string): ChatSticker | null {
  return stickersById.get(id) ?? null;
}

export function stickerName(id: string, t: (key: TranslationKey) => string): string {
  return t(stickerById(id)?.nameKey ?? 'stickerUnavailable');
}
