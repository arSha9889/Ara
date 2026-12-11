jest.mock('react-native', () => ({
  NativeModules: {
    AraChatContacts: {
      listContacts: jest.fn(),
      openInvite: jest.fn(),
    },
  },
}));

import { NativeModules } from 'react-native';

import { getDevicePhoneContacts, openPhoneContactInvite } from '../src/features/search/phoneContacts';

const nativeContacts = NativeModules.AraChatContacts as {
  listContacts: jest.Mock;
  openInvite: jest.Mock;
};

beforeEach(() => {
  nativeContacts.listContacts.mockReset();
  nativeContacts.openInvite.mockReset();
});

test('reads validated device contacts without changing their local names', async () => {
  nativeContacts.listContacts.mockResolvedValue([
    { id: '42', name: 'Мира', phoneNumbers: [' +7 999 123-45-67 ', '+7 999 123-45-67'] },
  ]);

  await expect(getDevicePhoneContacts()).resolves.toEqual([
    { id: '42', name: 'Мира', phoneNumbers: ['+7 999 123-45-67'] },
  ]);
});

test('opens an invitation only through the native SMS handoff', async () => {
  nativeContacts.openInvite.mockResolvedValue(undefined);

  await openPhoneContactInvite(' +7 999 123-45-67 ', ' Join AraChat ');

  expect(nativeContacts.openInvite).toHaveBeenCalledWith('+7 999 123-45-67', 'Join AraChat');
});
