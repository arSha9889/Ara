import * as Keychain from 'react-native-keychain';

import { LanguageStore } from '../src/localization/languageStore';

const keychain = Keychain as jest.Mocked<typeof Keychain>;

describe('LanguageStore', () => {
  beforeEach(() => {
    jest.clearAllMocks();
  });

  it('restores the persisted Kazakh preference', async () => {
    keychain.getGenericPassword.mockResolvedValue({
      password: 'kk',
      service: 'arachat.messenger.language',
      storage: Keychain.STORAGE_TYPE.AES_GCM_NO_AUTH,
      username: 'language',
    });

    await expect(new LanguageStore().load('ru')).resolves.toBe('kk');
  });

  it('stores Kazakh in a device-only Keychain entry', async () => {
    await new LanguageStore().save('kk');

    expect(keychain.setGenericPassword).toHaveBeenCalledWith(
      'language',
      'kk',
      expect.objectContaining({
        accessible: Keychain.ACCESSIBLE.WHEN_UNLOCKED_THIS_DEVICE_ONLY,
        service: 'arachat.messenger.language',
      }),
    );
  });
});
