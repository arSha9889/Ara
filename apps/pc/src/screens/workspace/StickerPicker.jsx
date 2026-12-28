import { useEffect, useRef, useState } from 'react';

import { AraButton } from '../../components/AraButton.jsx';
import { WorkspaceIcon as Icon } from '../../components/WorkspaceIcon.jsx';
import { STICKERS } from '../../features/chats/stickers.js';

export function StickerPicker({ id, isOpen, isSending, onClose, onSelect, t }) {
  const dialogRef = useRef(null);
  const [category, setCategory] = useState('main');
  const categories = [
    ['main', 'workspace.chatPanel.stickerCategoryMain'],
    ['games', 'workspace.chatPanel.stickerCategoryGames'],
    ['newYear', 'workspace.chatPanel.stickerCategoryNewYear'],
  ];
  const visibleStickers = STICKERS.filter((sticker) => sticker.category === category);

  useEffect(() => {
    if (!isOpen) return undefined;
    dialogRef.current?.focus();

    function closeOnEscape(event) {
      if (event.key === 'Escape' && !isSending) onClose();
    }

    window.addEventListener('keydown', closeOnEscape);
    return () => window.removeEventListener('keydown', closeOnEscape);
  }, [isOpen, isSending, onClose]);

  async function sendSticker(stickerId) {
    const sent = await onSelect(stickerId);
    if (sent) onClose();
  }

  if (!isOpen) return null;

  return <section className="sticker-picker" aria-label={t('workspace.chatPanel.stickerPanel')} id={id} ref={dialogRef} role="dialog" tabIndex="-1">
    <header className="sticker-picker-header">
      <div><strong>{t('workspace.chatPanel.stickerPanel')}</strong><span>{t('workspace.chatPanel.stickerPack')}</span></div>
      <AraButton aria-label={t('workspace.chatPanel.closeStickerPanel')} disabled={isSending} onClick={onClose} size="icon" type="button" variant="ghost"><Icon name="close" size={16} /></AraButton>
    </header>
    <div aria-label={t('workspace.chatPanel.stickerCategories')} className="sticker-category-tabs" role="tablist">
      {categories.map(([value, labelKey]) => <button aria-selected={category === value} className={`sticker-category-tab ${category === value ? 'is-selected' : ''}`} key={value} onClick={() => setCategory(value)} role="tab" type="button">{t(labelKey)}</button>)}
    </div>
    <div aria-label={t('workspace.chatPanel.stickerPack')} className="sticker-grid" role="list">
      {visibleStickers.map((sticker) => <div key={sticker.id} role="listitem"><button aria-label={t('workspace.chatPanel.sendSticker', { name: t(sticker.nameKey) })} className="sticker-picker-item" disabled={isSending} onClick={() => void sendSticker(sticker.id)} type="button">
        <img alt="" draggable="false" src={sticker.image} />
      </button></div>)}
    </div>
  </section>;
}
