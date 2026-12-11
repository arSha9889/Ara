import { Link, useParams } from 'react-router-dom';

import { useI18n } from '../../../app/providers/I18nProvider.jsx';
import { Icon } from '../../../shared/ui/Icon.jsx';
import { AraFooter } from '../components/AraFooter.jsx';
import { CometSiteHeader } from '../components/CometSiteHeader.jsx';

const USERNAME_PATTERN = /^[A-Za-z0-9]{3,32}$/;

export function PublicProfilePage() {
  const { username = '' } = useParams();
  const { t } = useI18n();
  const isValidUsername = USERNAME_PATTERN.test(username);

  return (
    <main className="public-page ara-page ara-public-profile-page" aria-labelledby="public-profile-title">
      <div className="ara-shell ara-public-profile-shell">
        <a className="ara-skip-link" href="#public-profile-content">{t('common.skipToContent')}</a>
        <CometSiteHeader activePage="download" />

        <section className="ara-public-profile-card" id="public-profile-content" tabIndex="-1">
          <span className="ara-public-profile-icon" aria-hidden="true"><Icon name="user" size={28} /></span>
          <p className="ara-overline">{t('profileShare.eyebrow')}</p>
          <h1 id="public-profile-title">
            {isValidUsername ? `@${username}` : t('profileShare.unavailableTitle')}
          </h1>
          <p>
            {isValidUsername ? t('profileShare.description') : t('profileShare.unavailableText')}
          </p>
          <Link className="ara-button ara-button-primary" to="/download">
            <Icon name="smartphone" size={19} />
            {t('profileShare.downloadAction')}
          </Link>
          <p className="ara-public-profile-note">{t('profileShare.openHint')}</p>
        </section>

        <AraFooter />
      </div>
    </main>
  );
}
