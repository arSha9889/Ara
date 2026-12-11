import { NativeModules } from 'react-native';

export interface DevicePhoneContact {
  id: string;
  name: string;
  phoneNumbers: string[];
}

interface NativeContactsModule {
  listContacts?: () => Promise<unknown>;
  openInvite?: (phoneNumber: string, message: string) => Promise<void>;
}

const nativeContacts = NativeModules.AraChatContacts as NativeContactsModule | undefined;

function isRecord(value: unknown): value is Record<string, unknown> {
  return Boolean(value) && typeof value === 'object' && !Array.isArray(value);
}

function parseDevicePhoneContacts(value: unknown): DevicePhoneContact[] {
  if (!Array.isArray(value)) {
    throw new Error('Не удалось прочитать контакты устройства.');
  }

  return value.map(contact => {
    if (
      !isRecord(contact) ||
      typeof contact.id !== 'string' ||
      !contact.id.trim() ||
      typeof contact.name !== 'string' ||
      !contact.name.trim() ||
      !Array.isArray(contact.phoneNumbers) ||
      contact.phoneNumbers.length === 0 ||
      !contact.phoneNumbers.every(phone => typeof phone === 'string' && phone.trim())
    ) {
      throw new Error('Контакт устройства имеет некорректный формат.');
    }

    return {
      id: contact.id.trim(),
      name: contact.name.trim(),
      phoneNumbers: [...new Set(contact.phoneNumbers.map(phone => phone.trim()))],
    };
  });
}

function nativeModuleOrThrow(): NativeContactsModule {
  if (!nativeContacts) {
    throw new Error('Импорт контактов недоступен в этой сборке приложения.');
  }
  return nativeContacts;
}

export async function getDevicePhoneContacts(): Promise<DevicePhoneContact[]> {
  const module = nativeModuleOrThrow();
  if (!module.listContacts) {
    throw new Error('Импорт контактов недоступен в этой сборке приложения.');
  }
  return parseDevicePhoneContacts(await module.listContacts());
}

export async function openPhoneContactInvite(phoneNumber: string, message: string): Promise<void> {
  const module = nativeModuleOrThrow();
  if (!module.openInvite) {
    throw new Error('Приглашение контакта недоступно в этой сборке приложения.');
  }
  await module.openInvite(phoneNumber.trim(), message.trim());
}
