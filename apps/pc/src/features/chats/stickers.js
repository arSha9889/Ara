import altSticker from '../../assets/stickers/ara-alt.jpeg';
import aksakalApprovesSticker from '../../assets/stickers/ara-aksakal-approves.jpeg';
import civilizationSticker from '../../assets/stickers/ara-civilization.jpeg';
import missedTrainSticker from '../../assets/stickers/ara-missed-train.jpeg';
import onAirSticker from '../../assets/stickers/ara-on-air.jpeg';
import ourElephantSticker from '../../assets/stickers/ara-our-elephant.jpeg';
import pureVibeSticker from '../../assets/stickers/ara-pure-vibe.jpeg';
import rahmetSticker from '../../assets/stickers/ara-rahmet.jpeg';
import sakhavudSticker from '../../assets/stickers/ara-sakhavud.jpeg';
import salamRelativesSticker from '../../assets/stickers/ara-salam-relatives.jpeg';
import schoolHolidaySticker from '../../assets/stickers/ara-school-holiday.jpeg';
import sigmaSticker from '../../assets/stickers/ara-sigma.jpeg';
import soliditySticker from '../../assets/stickers/ara-solidity.jpeg';
import teaSticker from '../../assets/stickers/ara-tea.jpeg';
import gameTimeSticker from '../../assets/stickers/ara-game-time.png';
import newYearGreetingsSticker from '../../assets/stickers/ara-new-year-greetings.png';
import newYearSealSticker from '../../assets/stickers/ara-new-year-seal.png';
import newYearSleepSticker from '../../assets/stickers/ara-new-year-sleep.png';

export const STICKERS = [
  { id: 'ara-alt', category: 'main', image: altSticker, nameKey: 'workspace.chatPanel.stickerAlt' },
  { id: 'ara-solidity', category: 'main', image: soliditySticker, nameKey: 'workspace.chatPanel.stickerSolidity' },
  { id: 'ara-school-holiday', category: 'main', image: schoolHolidaySticker, nameKey: 'workspace.chatPanel.stickerSchoolHoliday' },
  { id: 'ara-aksakal-approves', category: 'main', image: aksakalApprovesSticker, nameKey: 'workspace.chatPanel.stickerAksakalApproves' },
  { id: 'ara-sigma', category: 'main', image: sigmaSticker, nameKey: 'workspace.chatPanel.stickerSigma' },
  { id: 'ara-our-elephant', category: 'main', image: ourElephantSticker, nameKey: 'workspace.chatPanel.stickerOurElephant' },
  { id: 'ara-civilization', category: 'main', image: civilizationSticker, nameKey: 'workspace.chatPanel.stickerCivilization' },
  { id: 'ara-sakhavud', category: 'main', image: sakhavudSticker, nameKey: 'workspace.chatPanel.stickerSakhavud' },
  { id: 'ara-salam-relatives', category: 'main', image: salamRelativesSticker, nameKey: 'workspace.chatPanel.stickerSalamRelatives' },
  { id: 'ara-rahmet', category: 'main', image: rahmetSticker, nameKey: 'workspace.chatPanel.stickerRahmet' },
  { id: 'ara-tea', category: 'main', image: teaSticker, nameKey: 'workspace.chatPanel.stickerTea' },
  { id: 'ara-on-air', category: 'main', image: onAirSticker, nameKey: 'workspace.chatPanel.stickerOnAir' },
  { id: 'ara-pure-vibe', category: 'main', image: pureVibeSticker, nameKey: 'workspace.chatPanel.stickerPureVibe' },
  { id: 'ara-missed-train', category: 'main', image: missedTrainSticker, nameKey: 'workspace.chatPanel.stickerMissedTrain' },
  { id: 'ara-game-time', category: 'games', image: gameTimeSticker, nameKey: 'workspace.chatPanel.stickerGameTime' },
  { id: 'ara-new-year-seal', category: 'newYear', image: newYearSealSticker, nameKey: 'workspace.chatPanel.stickerNewYearSeal' },
  { id: 'ara-new-year-greetings', category: 'newYear', image: newYearGreetingsSticker, nameKey: 'workspace.chatPanel.stickerNewYearGreetings' },
  { id: 'ara-new-year-sleep', category: 'newYear', image: newYearSleepSticker, nameKey: 'workspace.chatPanel.stickerNewYearSleep' },
];

const STICKERS_BY_ID = new Map(STICKERS.map((sticker) => [sticker.id, sticker]));

export function stickerById(id) {
  return STICKERS_BY_ID.get(id) ?? null;
}

export function stickerName(id, t) {
  const sticker = stickerById(id);
  return sticker ? t(sticker.nameKey) : t('workspace.chatPanel.stickerUnavailable');
}
