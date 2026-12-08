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

export const STICKERS = [
  { id: 'ara-alt', image: altSticker, nameKey: 'workspace.chatPanel.stickerAlt' },
  { id: 'ara-solidity', image: soliditySticker, nameKey: 'workspace.chatPanel.stickerSolidity' },
  { id: 'ara-school-holiday', image: schoolHolidaySticker, nameKey: 'workspace.chatPanel.stickerSchoolHoliday' },
  { id: 'ara-aksakal-approves', image: aksakalApprovesSticker, nameKey: 'workspace.chatPanel.stickerAksakalApproves' },
  { id: 'ara-sigma', image: sigmaSticker, nameKey: 'workspace.chatPanel.stickerSigma' },
  { id: 'ara-our-elephant', image: ourElephantSticker, nameKey: 'workspace.chatPanel.stickerOurElephant' },
  { id: 'ara-civilization', image: civilizationSticker, nameKey: 'workspace.chatPanel.stickerCivilization' },
  { id: 'ara-sakhavud', image: sakhavudSticker, nameKey: 'workspace.chatPanel.stickerSakhavud' },
  { id: 'ara-salam-relatives', image: salamRelativesSticker, nameKey: 'workspace.chatPanel.stickerSalamRelatives' },
  { id: 'ara-rahmet', image: rahmetSticker, nameKey: 'workspace.chatPanel.stickerRahmet' },
  { id: 'ara-tea', image: teaSticker, nameKey: 'workspace.chatPanel.stickerTea' },
  { id: 'ara-on-air', image: onAirSticker, nameKey: 'workspace.chatPanel.stickerOnAir' },
  { id: 'ara-pure-vibe', image: pureVibeSticker, nameKey: 'workspace.chatPanel.stickerPureVibe' },
  { id: 'ara-missed-train', image: missedTrainSticker, nameKey: 'workspace.chatPanel.stickerMissedTrain' },
];

const STICKERS_BY_ID = new Map(STICKERS.map((sticker) => [sticker.id, sticker]));

export function stickerById(id) {
  return STICKERS_BY_ID.get(id) ?? null;
}

export function stickerName(id, t) {
  const sticker = stickerById(id);
  return sticker ? t(sticker.nameKey) : t('workspace.chatPanel.stickerUnavailable');
}
