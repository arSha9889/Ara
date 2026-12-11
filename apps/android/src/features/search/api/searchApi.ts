import { apiClient } from '../../../infrastructure/http/apiClient';

export interface PublicUserProfile {
  display_name: string;
  username: string;
  avatar_type: string;
  avatar_ref: string;
  optional_phone: string | null;
}

export interface PublicUser {
  id: string;
  is_official: boolean;
  profile: PublicUserProfile | null;
}

export interface PhoneContactMatchInput {
  contactId: string;
  phoneNumbers: string[];
}

export interface PhoneContactMatch {
  contact_id: string;
  user: PublicUser;
}

export const phoneContactMatchBatchSize = 200;

export function normalizeUserSearchQuery(query: string): string {
  return query.trim().replace(/^@/, '');
}

export function searchPublicUsers(query: string): Promise<PublicUser[]> {
  const normalizedQuery = normalizeUserSearchQuery(query);

  return apiClient.request<PublicUser[]>(
    `/api/users/search?query=${encodeURIComponent(normalizedQuery)}`,
  );
}

export function getPublicUser(identifier: string): Promise<PublicUser> {
  const normalizedIdentifier = normalizeUserSearchQuery(identifier);

  return apiClient.request<PublicUser>(`/api/users/${encodeURIComponent(normalizedIdentifier)}`);
}

export function matchPhoneContacts(contacts: PhoneContactMatchInput[]): Promise<PhoneContactMatch[]> {
  return apiClient.request<PhoneContactMatch[]>('/api/users/contacts/match', {
    method: 'POST',
    body: {
      contacts: contacts.map(contact => ({
        contact_id: contact.contactId,
        phone_numbers: contact.phoneNumbers,
      })),
    },
  });
}
