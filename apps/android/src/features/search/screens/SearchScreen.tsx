import { useCallback, useEffect, useRef, useState } from 'react';
import { useFocusEffect, useNavigation, useRoute } from '@react-navigation/native';
import type { RouteProp } from '@react-navigation/native';
import type { NativeStackNavigationProp } from '@react-navigation/native-stack';
import {
  ActivityIndicator,
  Alert,
  PermissionsAndroid,
  Platform,
  Pressable,
  StyleSheet,
  Text,
  TextInput,
  View,
  type TextInputInstance,
} from 'react-native';

import type { RootStackParamList } from '../../../navigation/AppNavigator';
import type { MainTabParamList } from '../../../navigation/MainTabs';
import { authErrorKey } from '../../auth/authError';
import { createDirectChatForUser } from '../../chats/api/chatApi';
import { ChatAvatar } from '../../chats/components/ChatAvatar';
import { useSession } from '../../auth/session/useSession';
import { useI18n } from '../../../localization/I18nProvider';
import { spacing, type AppColors } from '../../../theme/theme';
import { useTheme, useThemedStyles } from '../../../theme/ThemeProvider';
import { AppScreen } from '../../../ui/AppScreen';
import { AnimatedBottomSheet } from '../../../ui/AnimatedBottomSheet';
import { EmptyState } from '../../../ui/EmptyState';
import { Icon } from '../../../ui/Icon';
import { InterfaceIcon } from '../../../ui/InterfaceIcon';
import { PrimaryButton } from '../../../ui/PrimaryButton';
import { ReportUserSheet } from '../../safety/components/ReportUserSheet';
import { blockUser } from '../../safety/api/safetyApi';
import { useDirectCall } from '../../calls/DirectCallProvider';
import {
  normalizeUserSearchQuery,
  getPublicUser,
  matchPhoneContacts,
  phoneContactMatchBatchSize,
  searchPublicUsers,
  type PublicUser,
} from '../api/searchApi';
import {
  getDevicePhoneContacts,
  openPhoneContactInvite,
  type DevicePhoneContact,
} from '../phoneContacts';
import { publicProfileUrl } from '../profileLinks';

function publicUserName(user: PublicUser, fallback: string): string {
  return user.profile?.display_name || user.profile?.username || fallback;
}

interface MatchedPhoneContact {
  contact: DevicePhoneContact;
  user: PublicUser;
}

function chunkContacts(contacts: DevicePhoneContact[]): DevicePhoneContact[][] {
  const chunks: DevicePhoneContact[][] = [];

  for (let index = 0; index < contacts.length; index += phoneContactMatchBatchSize) {
    chunks.push(contacts.slice(index, index + phoneContactMatchBatchSize));
  }

  return chunks;
}

export function SearchScreen() {
  const { t } = useI18n();
  const { colors, sharedStyles } = useTheme();
  const styles = useThemedStyles(createStyles);
  const { session } = useSession();
  const navigation = useNavigation<NativeStackNavigationProp<RootStackParamList>>();
  const route = useRoute<RouteProp<MainTabParamList, 'Search'>>();
  const { call, startCall, startVideoCall } = useDirectCall();
  const inputRef = useRef<TextInputInstance>(null);
  const [query, setQuery] = useState('');
  const [results, setResults] = useState<PublicUser[]>([]);
  const [selectedUser, setSelectedUser] = useState<PublicUser | null>(null);
  const [error, setError] = useState('');
  const [isSearching, setIsSearching] = useState(false);
  const [isOpeningChat, setIsOpeningChat] = useState(false);
  const [isStartingCall, setIsStartingCall] = useState(false);
  const [isBlocking, setIsBlocking] = useState(false);
  const [isReportVisible, setIsReportVisible] = useState(false);
  const [isSyncingContacts, setIsSyncingContacts] = useState(false);
  const [phoneContactsSynced, setPhoneContactsSynced] = useState(false);
  const [matchedPhoneContacts, setMatchedPhoneContacts] = useState<MatchedPhoneContact[]>([]);
  const [invitablePhoneContacts, setInvitablePhoneContacts] = useState<DevicePhoneContact[]>([]);
  const [inviteContact, setInviteContact] = useState<DevicePhoneContact | null>(null);
  const [contactsError, setContactsError] = useState('');
  const openedProfileLinkId = useRef<string | null>(null);
  const normalizedQuery = normalizeUserSearchQuery(query);
  const hasSearchQuery = normalizedQuery.length >= 2;
  const isCallMode = route.params?.mode === 'call';
  const profileInviteUrl = publicProfileUrl(session?.user.username);

  useEffect(() => {
    const profileUsername = route.params?.profileUsername;
    const profileLinkId = route.params?.profileLinkId ?? profileUsername;
    let active = true;

    if (!profileUsername || !profileLinkId || openedProfileLinkId.current === profileLinkId) {
      return () => {
        active = false;
      };
    }

    openedProfileLinkId.current = profileLinkId;
    setError('');
    getPublicUser(profileUsername)
      .then(user => {
        if (active) {
          setSelectedUser(user);
        }
      })
      .catch(nextError => {
        if (active) {
          setError(t(authErrorKey(nextError)));
        }
      });

    return () => {
      active = false;
    };
  }, [route.params?.profileLinkId, route.params?.profileUsername, t]);

  useFocusEffect(
    useCallback(() => {
      const timeout = setTimeout(() => inputRef.current?.focus(), 100);
      return () => clearTimeout(timeout);
    }, []),
  );

  useEffect(() => {
    let active = true;

    if (!hasSearchQuery) {
      setResults([]);
      setError('');
      setIsSearching(false);
      return () => {
        active = false;
      };
    }

    setIsSearching(true);
    setError('');
    const timeout = setTimeout(() => {
      searchPublicUsers(normalizedQuery)
        .then(users => {
          if (active) {
            setResults(users.filter(user => user.id !== session?.user.id));
          }
        })
        .catch(nextError => {
          if (active) {
            setResults([]);
            setError(t(authErrorKey(nextError)));
          }
        })
        .finally(() => {
          if (active) {
            setIsSearching(false);
          }
        });
    }, 300);

    return () => {
      active = false;
      clearTimeout(timeout);
    };
  }, [hasSearchQuery, normalizedQuery, session?.user.id, t]);

  async function openChatForUser(user: PublicUser | null): Promise<void> {
    if (!user || isOpeningChat) {
      return;
    }

    setError('');
    setIsOpeningChat(true);

    try {
      const chat = await createDirectChatForUser(user.id);
      const title = chat.peer?.display_name || chat.peer?.username || publicUserName(user, t('chatsDirectFallback'));
      setSelectedUser(null);
      navigation.navigate('MainTabs', { params: { mode: undefined }, screen: 'Search' });
      navigation.navigate('Chat', {
        chatId: chat.id,
        title,
        peerUserId: user.id,
        peerIsOnline: chat.peer?.is_online,
        peerLastSeenAt: chat.peer?.last_seen_at,
      });
    } catch (nextError) {
      setError(t(authErrorKey(nextError)));
    } finally {
      setIsOpeningChat(false);
    }
  }

  async function startCallForUser(
    user: PublicUser | null,
    callType: 'audio' | 'video',
  ): Promise<void> {
    if (!user || isOpeningChat || isStartingCall || isBlocking || call) {
      return;
    }

    setError('');
    setIsStartingCall(true);
    try {
      const chat = await createDirectChatForUser(user.id);
      const title = chat.peer?.display_name || chat.peer?.username || publicUserName(user, t('chatsDirectFallback'));
      setSelectedUser(null);
      navigation.navigate('Chat', {
        chatId: chat.id,
        title,
        peerUserId: user.id,
        peerIsOnline: chat.peer?.is_online,
        peerLastSeenAt: chat.peer?.last_seen_at,
      });
      const start = callType === 'video' ? startVideoCall : startCall;
      await start({ chatId: chat.id, peerName: title, peerUserId: user.id });
    } catch (nextError) {
      setError(t(authErrorKey(nextError)));
    } finally {
      setIsStartingCall(false);
    }
  }

  async function syncPhoneContacts(): Promise<void> {
    if (isSyncingContacts || Platform.OS !== 'android') {
      return;
    }

    setContactsError('');
    setIsSyncingContacts(true);
    try {
      const permission = await PermissionsAndroid.request(PermissionsAndroid.PERMISSIONS.READ_CONTACTS);
      if (permission !== PermissionsAndroid.RESULTS.GRANTED) {
        setPhoneContactsSynced(false);
        setMatchedPhoneContacts([]);
        setInvitablePhoneContacts([]);
        setContactsError(t('contactsPermissionDenied'));
        return;
      }

      const contacts = await getDevicePhoneContacts();
      const matches = (
        await Promise.all(
          chunkContacts(contacts).map(chunk =>
            matchPhoneContacts(chunk.map(contact => ({
              contactId: contact.id,
              phoneNumbers: contact.phoneNumbers.slice(0, 16),
            }))),
          ),
        )
      ).flat();
      const contactsById = new Map(contacts.map(contact => [contact.id, contact]));
      const matchedContactIds = new Set<string>();
      const seenMatches = new Set<string>();
      const resolvedMatches: MatchedPhoneContact[] = [];

      matches.forEach(match => {
        const contact = contactsById.get(match.contact_id);
        const matchKey = `${match.contact_id}:${match.user.id}`;
        if (!contact || match.user.id === session?.user.id || seenMatches.has(matchKey)) {
          return;
        }
        seenMatches.add(matchKey);
        matchedContactIds.add(contact.id);
        resolvedMatches.push({ contact, user: match.user });
      });

      setMatchedPhoneContacts(resolvedMatches);
      setInvitablePhoneContacts(contacts.filter(contact => !matchedContactIds.has(contact.id)));
      setPhoneContactsSynced(true);
    } catch (nextError) {
      setPhoneContactsSynced(false);
      setMatchedPhoneContacts([]);
      setInvitablePhoneContacts([]);
      setContactsError(t(authErrorKey(nextError)));
    } finally {
      setIsSyncingContacts(false);
    }
  }

  async function sendPhoneContactInvite(kind: 'install' | 'profile'): Promise<void> {
    const phoneNumber = inviteContact?.phoneNumbers[0];
    if (!phoneNumber) {
      return;
    }

    setContactsError('');
    try {
      const message = kind === 'profile' && profileInviteUrl
        ? `${t('contactsInviteProfileMessage')} ${profileInviteUrl}`
        : t('contactsInviteMessage');
      setInviteContact(null);
      await openPhoneContactInvite(phoneNumber, message);
    } catch {
      setContactsError(t('contactsInviteUnavailable'));
    }
  }

  const selectedName = selectedUser ? publicUserName(selectedUser, t('profileFallback')) : '';

  function confirmBlockSelectedUser(): void {
    if (!selectedUser || isBlocking || isOpeningChat) {
      return;
    }

    Alert.alert(t('blockUser'), t('blockUserConfirm'), [
      { text: t('cancel'), style: 'cancel' },
      {
        text: t('blockUser'),
        style: 'destructive',
        onPress: () => {
          blockSelectedUser().catch(() => undefined);
        },
      },
    ]);
  }

  async function blockSelectedUser(): Promise<void> {
    if (!selectedUser || isBlocking || isOpeningChat) {
      return;
    }

    setError('');
    setIsBlocking(true);
    try {
      await blockUser(selectedUser.id);
      setResults(current => current.filter(user => user.id !== selectedUser.id));
      setSelectedUser(null);
    } catch (nextError) {
      setError(t(authErrorKey(nextError)));
    } finally {
      setIsBlocking(false);
    }
  }

  return (
    <AppScreen>
      <Text style={sharedStyles.eyebrow}>{t(isCallMode ? 'newCallSearchEyebrow' : 'newConnections')}</Text>
      <Text style={sharedStyles.title}>{t(isCallMode ? 'newCallSearchTitle' : 'contacts')}</Text>
      <Text style={styles.intro}>{t(isCallMode ? 'newCallSearchDescription' : 'searchIntro')}</Text>

      {!isCallMode ? (
        <View style={[sharedStyles.glassCard, styles.contactsSyncCard]}>
          <View style={styles.contactsSyncCopy}>
            <View accessibilityElementsHidden style={styles.contactsSyncIcon}>
              <Icon color={colors.primary} name="groups" size={22} />
            </View>
            <View style={styles.contactsSyncText}>
              <Text style={styles.contactsSyncTitle}>{t('contactsSyncTitle')}</Text>
              <Text style={styles.contactsSyncDescription}>{t('contactsSyncDescription')}</Text>
            </View>
          </View>
          <Pressable
            accessibilityLabel={t(isSyncingContacts ? 'contactsSyncing' : 'contactsSyncAction')}
            accessibilityRole="button"
            accessibilityState={{ disabled: isSyncingContacts }}
            disabled={isSyncingContacts}
            onPress={() => {
              syncPhoneContacts().catch(() => undefined);
            }}
            style={({ pressed }) => [
              styles.contactsSyncButton,
              isSyncingContacts && styles.contactsSyncButtonDisabled,
              pressed && !isSyncingContacts && styles.contactsSyncButtonPressed,
            ]}
          >
            {isSyncingContacts ? <ActivityIndicator color={colors.onAccent} size="small" /> : null}
            <Text style={styles.contactsSyncButtonLabel}>
              {t(isSyncingContacts ? 'contactsSyncing' : 'contactsSyncAction')}
            </Text>
          </Pressable>
        </View>
      ) : null}

      <View style={styles.searchBox}>
        <Icon color={colors.primary} name="search" size={22} />
        <TextInput
          accessibilityLabel={t('searchInput')}
          autoCapitalize="none"
          autoCorrect={false}
          autoComplete="off"
          autoFocus
          clearButtonMode="while-editing"
          onChangeText={setQuery}
          placeholder={t('searchInput')}
          placeholderTextColor={colors.textFaint}
          ref={inputRef}
          style={styles.input}
          value={query}
        />
        {isSearching ? <ActivityIndicator color={colors.primary} size="small" /> : null}
      </View>

      <Text style={styles.hint}>{t('searchHint')}</Text>

      {error ? (
        <View accessibilityRole="alert" style={[sharedStyles.glassCard, styles.errorCard]}>
          <Text style={styles.errorText}>{error}</Text>
        </View>
      ) : null}

      {contactsError ? (
        <View accessibilityRole="alert" style={[sharedStyles.glassCard, styles.errorCard]}>
          <Text style={styles.errorText}>{contactsError}</Text>
        </View>
      ) : null}

      {!isCallMode && phoneContactsSynced ? (
        <View style={styles.phoneContactSections}>
          <View style={styles.phoneContactSection}>
            <Text style={styles.phoneContactSectionTitle}>{t('contactsOnAraChat')}</Text>
            <Text style={styles.phoneContactSectionDescription}>{t('contactsOnAraChatDescription')}</Text>
            {matchedPhoneContacts.length > 0 ? matchedPhoneContacts.map(({ contact, user }) => (
              <Pressable
                accessibilityHint={t('searchOpenProfile')}
                accessibilityLabel={contact.name}
                accessibilityRole="button"
                key={`${contact.id}:${user.id}`}
                onPress={() => setSelectedUser(user)}
                style={({ pressed }) => [styles.result, pressed && styles.resultPressed]}
              >
                <ChatAvatar
                  avatarRef={user.profile?.avatar_ref}
                  avatarType={user.profile?.avatar_type}
                  label={contact.name}
                  size="regular"
                />
                <View style={styles.resultCopy}>
                  <View style={styles.resultTitleRow}>
                    <Text numberOfLines={1} style={styles.resultName}>{contact.name}</Text>
                    {user.is_official ? <Text accessibilityLabel={t('officialAccount')} style={styles.officialMark}>✓</Text> : null}
                  </View>
                  <Text numberOfLines={1} style={styles.username}>
                    {user.profile?.username ? `@${user.profile.username}` : publicUserName(user, t('profileFallback'))}
                  </Text>
                </View>
                <View accessibilityElementsHidden style={styles.chevron}>
                  <Icon color={colors.textFaint} name="chevronRight" size={20} />
                </View>
              </Pressable>
            )) : <Text style={styles.phoneContactEmpty}>{t('contactsOnAraChatEmpty')}</Text>}
          </View>

          {invitablePhoneContacts.length > 0 ? (
            <View style={styles.phoneContactSection}>
              <Text style={styles.phoneContactSectionTitle}>{t('contactsInviteTitle')}</Text>
              <Text style={styles.phoneContactSectionDescription}>{t('contactsInviteDescription')}</Text>
              {invitablePhoneContacts.map(contact => (
                <View key={contact.id} style={styles.invitableContact}>
                  <View style={styles.invitableContactCopy}>
                    <Text numberOfLines={1} style={styles.resultName}>{contact.name}</Text>
                    <Text numberOfLines={1} style={styles.username}>{contact.phoneNumbers[0]}</Text>
                  </View>
                  <Pressable
                    accessibilityLabel={`${t('contactsInvite')}: ${contact.name}`}
                    accessibilityRole="button"
                    onPress={() => setInviteContact(contact)}
                    style={({ pressed }) => [styles.inviteButton, pressed && styles.inviteButtonPressed]}
                  >
                    <Text style={styles.inviteButtonLabel}>{t('contactsInvite')}</Text>
                  </Pressable>
                </View>
              ))}
            </View>
          ) : null}
        </View>
      ) : null}

      {!hasSearchQuery && !phoneContactsSynced ? (
        <View style={styles.emptyState}>
          <EmptyState
            description={t('searchEmptyDescription')}
            icon={isCallMode ? 'call' : undefined}
            title={t('searchEmptyTitle')}
          />
        </View>
      ) : null}

      {hasSearchQuery && !isSearching && !error && results.length === 0 ? (
        <View style={styles.emptyState}>
          <EmptyState
            description={t('searchNoResultsDescription')}
            icon={isCallMode ? 'call' : undefined}
            title={t('searchNoResultsTitle')}
          />
        </View>
      ) : null}

      {results.length > 0 ? (
        <View accessibilityLabel={t('searchResults')} style={styles.results}>
          {results.map(user => {
            const name = publicUserName(user, t('profileFallback'));

            return (
              <Pressable
                accessibilityHint={t('searchOpenProfile')}
                accessibilityLabel={name}
                accessibilityRole="button"
                key={user.id}
                onPress={() => setSelectedUser(user)}
                style={({ pressed }) => [styles.result, pressed && styles.resultPressed]}
              >
                <ChatAvatar
                  avatarRef={user.profile?.avatar_ref}
                  avatarType={user.profile?.avatar_type}
                  label={name}
                  size="regular"
                />
                <View style={styles.resultCopy}>
                  <View style={styles.resultTitleRow}>
                    <Text numberOfLines={1} style={styles.resultName}>{name}</Text>
                    {user.is_official ? <Text accessibilityLabel={t('officialAccount')} style={styles.officialMark}>✓</Text> : null}
                  </View>
                  {user.profile?.username ? <Text style={styles.username}>@{user.profile.username}</Text> : null}
                </View>
                <View accessibilityElementsHidden style={styles.chevron}>
                  <Icon color={colors.textFaint} name="chevronRight" size={20} />
                </View>
              </Pressable>
            );
          })}
        </View>
      ) : null}

      <AnimatedBottomSheet
        accessibilityLabel={t('close')}
        onClose={() => setSelectedUser(null)}
        sheetStyle={styles.sheet}
        visible={Boolean(selectedUser)}
      >
          <View>
            <View style={styles.sheetHandle} />
            <ChatAvatar
              avatarRef={selectedUser?.profile?.avatar_ref}
              avatarType={selectedUser?.profile?.avatar_type}
              label={selectedName}
              size="large"
            />
            <View style={styles.sheetTitleRow}>
              <Text numberOfLines={1} style={styles.sheetTitle}>{selectedName}</Text>
              {selectedUser?.is_official ? <Text accessibilityLabel={t('officialAccount')} style={styles.officialMark}>✓</Text> : null}
            </View>
            {selectedUser?.profile?.username ? <Text style={styles.sheetUsername}>@{selectedUser.profile.username}</Text> : null}
            <Text style={styles.sheetDescription}>{t(isCallMode ? 'newCallSearchDescription' : 'searchProfileDescription')}</Text>
            {error ? <Text accessibilityRole="alert" style={styles.sheetError}>{error}</Text> : null}
            {isCallMode ? (
              <View style={styles.callActions}>
                <Pressable
                  accessibilityLabel={t('callAudio')}
                  accessibilityRole="button"
                  accessibilityState={{ disabled: isStartingCall || isBlocking || Boolean(call) }}
                  disabled={isStartingCall || isBlocking || Boolean(call)}
                  onPress={() => {
                    startCallForUser(selectedUser, 'audio').catch(() => undefined);
                  }}
                  style={({ pressed }) => [
                    styles.callAction,
                    (isStartingCall || isBlocking || call) && styles.callActionDisabled,
                    pressed && !isStartingCall && !isBlocking && !call && styles.callActionPressed,
                  ]}
                >
                  <InterfaceIcon color={colors.onAccent} name="phoneCall" size={20} />
                  <Text style={styles.callActionLabel}>{isStartingCall ? t('startingCall') : t('callAudio')}</Text>
                </Pressable>
                <Pressable
                  accessibilityLabel={t('callVideo')}
                  accessibilityRole="button"
                  accessibilityState={{ disabled: isStartingCall || isBlocking || Boolean(call) }}
                  disabled={isStartingCall || isBlocking || Boolean(call)}
                  onPress={() => {
                    startCallForUser(selectedUser, 'video').catch(() => undefined);
                  }}
                  style={({ pressed }) => [
                    styles.callAction,
                    styles.videoCallAction,
                    (isStartingCall || isBlocking || call) && styles.callActionDisabled,
                    pressed && !isStartingCall && !isBlocking && !call && styles.callActionPressed,
                  ]}
                >
                  <InterfaceIcon color={colors.primary} name="videoCamera" size={20} />
                  <Text style={styles.videoCallActionLabel}>{isStartingCall ? t('startingCall') : t('callVideo')}</Text>
                </Pressable>
              </View>
            ) : (
              <PrimaryButton
                disabled={isOpeningChat || isBlocking}
                label={isOpeningChat ? t('openingChat') : t('writeMessage')}
                onPress={() => {
                  openChatForUser(selectedUser).catch(() => undefined);
                }}
              />
            )}
            <View style={styles.safetyActions}>
              <Pressable
                accessibilityRole="button"
                disabled={isOpeningChat || isStartingCall || isBlocking}
                onPress={() => setIsReportVisible(true)}
                style={({ pressed }) => [
                  styles.safetyButton,
                  pressed && !isOpeningChat && !isStartingCall && !isBlocking && styles.safetyButtonPressed,
                ]}
              >
                <Text style={styles.safetyButtonLabel}>{t('reportUser')}</Text>
              </Pressable>
              <Pressable
                accessibilityRole="button"
                disabled={isOpeningChat || isStartingCall || isBlocking}
                onPress={confirmBlockSelectedUser}
                style={({ pressed }) => [
                  styles.safetyButton,
                  styles.blockButton,
                  pressed && !isOpeningChat && !isStartingCall && !isBlocking && styles.safetyButtonPressed,
                ]}
              >
                <Text style={styles.blockButtonLabel}>
                  {isBlocking ? '…' : t('blockUser')}
                </Text>
              </Pressable>
            </View>
          </View>
      </AnimatedBottomSheet>
      <AnimatedBottomSheet
        accessibilityLabel={t('close')}
        onClose={() => setInviteContact(null)}
        sheetStyle={styles.inviteSheet}
        visible={Boolean(inviteContact)}
      >
        <View>
          <View style={styles.sheetHandle} />
          <Text style={styles.inviteSheetTitle}>{t('contactsInviteTitle')}</Text>
          <Text numberOfLines={1} style={styles.inviteSheetContact}>{inviteContact?.name}</Text>
          <Text style={styles.inviteSheetDescription}>{t('contactsInviteDescription')}</Text>
          <View style={styles.inviteOptions}>
            <Pressable
              accessibilityLabel={t('contactsInviteInstallLink')}
              accessibilityRole="button"
              onPress={() => {
                sendPhoneContactInvite('install').catch(() => undefined);
              }}
              style={({ pressed }) => [
                styles.inviteOption,
                styles.inviteInstallOption,
                pressed && styles.inviteInstallOptionPressed,
              ]}
            >
              <Icon color={colors.onAccent} name="download" size={22} />
              <View style={styles.inviteOptionCopy}>
                <Text style={styles.inviteInstallOptionTitle}>{t('contactsInviteInstallLink')}</Text>
                <Text style={styles.inviteInstallOptionDescription}>{t('contactsInviteInstallLinkDescription')}</Text>
              </View>
            </Pressable>
            <Pressable
              accessibilityLabel={t('contactsInviteProfileLink')}
              accessibilityRole="button"
              accessibilityState={{ disabled: !profileInviteUrl }}
              disabled={!profileInviteUrl}
              onPress={() => {
                sendPhoneContactInvite('profile').catch(() => undefined);
              }}
              style={({ pressed }) => [
                styles.inviteOption,
                styles.inviteProfileOption,
                !profileInviteUrl && styles.inviteOptionDisabled,
                pressed && profileInviteUrl && styles.inviteProfileOptionPressed,
              ]}
            >
              <Icon color={colors.primary} name="profile" size={22} />
              <View style={styles.inviteOptionCopy}>
                <Text style={styles.inviteProfileOptionTitle}>{t('contactsInviteProfileLink')}</Text>
                <Text style={styles.inviteProfileOptionDescription}>{t('contactsInviteProfileLinkDescription')}</Text>
              </View>
            </Pressable>
          </View>
        </View>
      </AnimatedBottomSheet>
      <ReportUserSheet
        onClose={() => setIsReportVisible(false)}
        onSubmitted={() => Alert.alert(t('reportSubmitted'))}
        userId={selectedUser?.id ?? null}
        visible={isReportVisible}
      />
    </AppScreen>
  );
}

function createStyles(colors: AppColors) {
  return StyleSheet.create({
  intro: {
    color: colors.textMuted,
    fontSize: 16,
    lineHeight: 23,
    marginTop: spacing.xs,
  },
  contactsSyncCard: {
    marginTop: spacing.lg,
    padding: spacing.md,
  },
  contactsSyncCopy: {
    alignItems: 'flex-start',
    flexDirection: 'row',
    gap: spacing.sm,
  },
  contactsSyncIcon: {
    alignItems: 'center',
    backgroundColor: colors.accentSubtle,
    borderRadius: 14,
    height: 44,
    justifyContent: 'center',
    width: 44,
  },
  contactsSyncText: {
    flex: 1,
  },
  contactsSyncTitle: {
    color: colors.text,
    fontSize: 16,
    fontWeight: '700',
  },
  contactsSyncDescription: {
    color: colors.textMuted,
    fontSize: 13,
    lineHeight: 19,
    marginTop: 3,
  },
  contactsSyncButton: {
    alignItems: 'center',
    backgroundColor: colors.primaryStrong,
    borderRadius: 12,
    flexDirection: 'row',
    gap: spacing.xs,
    justifyContent: 'center',
    marginTop: spacing.md,
    minHeight: 48,
    paddingHorizontal: spacing.md,
  },
  contactsSyncButtonDisabled: {
    opacity: 0.58,
  },
  contactsSyncButtonPressed: {
    backgroundColor: colors.primaryPressed,
  },
  contactsSyncButtonLabel: {
    color: colors.onAccent,
    fontSize: 15,
    fontWeight: '700',
  },
  searchBox: {
    alignItems: 'center',
    backgroundColor: colors.input,
    borderColor: colors.glassBorder,
    borderRadius: 16,
    borderWidth: StyleSheet.hairlineWidth,
    flexDirection: 'row',
    marginTop: spacing.lg,
    minHeight: 56,
    paddingHorizontal: spacing.md,
  },
  input: {
    color: colors.text,
    flex: 1,
    fontSize: 16,
    minHeight: 48,
  },
  emptyState: {
    marginTop: spacing.lg,
  },
  hint: {
    color: colors.textFaint,
    fontSize: 13,
    lineHeight: 19,
    marginTop: spacing.sm,
  },
  errorCard: {
    marginTop: spacing.md,
    padding: spacing.md,
  },
  errorText: {
    color: colors.danger,
    fontSize: 14,
    lineHeight: 20,
  },
  results: {
    marginTop: spacing.md,
  },
  phoneContactSections: {
    marginTop: spacing.lg,
  },
  phoneContactSection: {
    marginBottom: spacing.xl,
  },
  phoneContactSectionTitle: {
    color: colors.text,
    fontSize: 18,
    fontWeight: '700',
  },
  phoneContactSectionDescription: {
    color: colors.textMuted,
    fontSize: 13,
    lineHeight: 19,
    marginTop: spacing.xs,
  },
  phoneContactEmpty: {
    color: colors.textMuted,
    fontSize: 14,
    lineHeight: 20,
    marginTop: spacing.md,
  },
  result: {
    alignItems: 'center',
    borderBottomColor: colors.divider,
    borderBottomWidth: StyleSheet.hairlineWidth,
    flexDirection: 'row',
    gap: spacing.sm,
    minHeight: 72,
    paddingVertical: spacing.sm,
  },
  resultPressed: {
    backgroundColor: colors.surface,
  },
  invitableContact: {
    alignItems: 'center',
    borderBottomColor: colors.divider,
    borderBottomWidth: StyleSheet.hairlineWidth,
    flexDirection: 'row',
    gap: spacing.sm,
    minHeight: 68,
    paddingVertical: spacing.sm,
  },
  invitableContactCopy: {
    flex: 1,
  },
  inviteButton: {
    alignItems: 'center',
    borderColor: colors.primary,
    borderRadius: 12,
    borderWidth: StyleSheet.hairlineWidth,
    justifyContent: 'center',
    minHeight: 44,
    paddingHorizontal: spacing.sm,
  },
  inviteButtonPressed: {
    backgroundColor: colors.accentSubtle,
  },
  inviteButtonLabel: {
    color: colors.primary,
    fontSize: 14,
    fontWeight: '700',
  },
  resultCopy: {
    flex: 1,
  },
  resultTitleRow: {
    alignItems: 'center',
    flexDirection: 'row',
    gap: spacing.xs,
  },
  resultName: {
    color: colors.text,
    flexShrink: 1,
    fontSize: 16,
    fontWeight: '600',
  },
  officialMark: {
    color: colors.primary,
    fontSize: 15,
    fontWeight: '600',
  },
  username: {
    color: colors.textMuted,
    fontSize: 14,
    marginTop: 2,
  },
  chevron: {
    alignItems: 'center',
    height: 32,
    justifyContent: 'center',
    width: 24,
  },
  sheet: {
    alignItems: 'center',
  },
  inviteSheet: {
    alignItems: 'stretch',
  },
  sheetHandle: {
    backgroundColor: colors.textFaint,
    borderRadius: 2,
    height: 4,
    marginBottom: spacing.lg,
    opacity: 0.7,
    width: 40,
  },
  sheetTitleRow: {
    alignItems: 'center',
    flexDirection: 'row',
    gap: spacing.xs,
    marginTop: spacing.md,
    maxWidth: '100%',
  },
  sheetTitle: {
    color: colors.text,
    flexShrink: 1,
    fontSize: 22,
    fontWeight: '700',
  },
  sheetUsername: {
    color: colors.primary,
    fontSize: 16,
    marginTop: 4,
  },
  sheetDescription: {
    color: colors.textMuted,
    fontSize: 14,
    lineHeight: 20,
    marginBottom: spacing.lg,
    marginTop: spacing.md,
    textAlign: 'center',
  },
  inviteSheetTitle: {
    color: colors.text,
    fontSize: 22,
    fontWeight: '700',
    textAlign: 'center',
  },
  inviteSheetContact: {
    color: colors.primary,
    fontSize: 16,
    marginTop: spacing.xs,
    textAlign: 'center',
  },
  inviteSheetDescription: {
    color: colors.textMuted,
    fontSize: 14,
    lineHeight: 20,
    marginTop: spacing.md,
    textAlign: 'center',
  },
  inviteOptions: {
    gap: spacing.sm,
    marginTop: spacing.lg,
  },
  inviteOption: {
    alignItems: 'center',
    borderRadius: 14,
    flexDirection: 'row',
    gap: spacing.sm,
    minHeight: 64,
    paddingHorizontal: spacing.md,
    paddingVertical: spacing.sm,
  },
  inviteOptionCopy: {
    flex: 1,
  },
  inviteInstallOption: {
    backgroundColor: colors.primaryStrong,
  },
  inviteInstallOptionPressed: {
    backgroundColor: colors.primaryPressed,
  },
  inviteProfileOption: {
    backgroundColor: colors.surfaceRaised,
    borderColor: colors.primary,
    borderWidth: StyleSheet.hairlineWidth,
  },
  inviteProfileOptionPressed: {
    backgroundColor: colors.accentSubtle,
  },
  inviteOptionDisabled: {
    opacity: 0.48,
  },
  inviteInstallOptionTitle: {
    color: colors.onAccent,
    fontSize: 15,
    fontWeight: '700',
  },
  inviteProfileOptionTitle: {
    color: colors.primary,
    fontSize: 15,
    fontWeight: '700',
  },
  inviteInstallOptionDescription: {
    color: colors.onAccentMuted,
    fontSize: 13,
    lineHeight: 18,
    marginTop: 2,
  },
  inviteProfileOptionDescription: {
    color: colors.textMuted,
    fontSize: 13,
    lineHeight: 18,
    marginTop: 2,
  },
  callActions: {
    flexDirection: 'row',
    gap: spacing.sm,
    width: '100%',
  },
  callAction: {
    alignItems: 'center',
    backgroundColor: colors.primaryStrong,
    borderRadius: 14,
    flex: 1,
    flexDirection: 'row',
    gap: spacing.xs,
    justifyContent: 'center',
    minHeight: 52,
    paddingHorizontal: spacing.sm,
  },
  videoCallAction: {
    backgroundColor: colors.surfaceRaised,
    borderColor: colors.primary,
    borderWidth: StyleSheet.hairlineWidth,
  },
  callActionPressed: {
    backgroundColor: colors.primaryPressed,
  },
  callActionDisabled: {
    opacity: 0.45,
  },
  callActionLabel: {
    color: colors.onAccent,
    fontSize: 14,
    fontWeight: '700',
  },
  videoCallActionLabel: {
    color: colors.primary,
    fontSize: 14,
    fontWeight: '700',
  },
  sheetError: {
    alignSelf: 'stretch',
    color: colors.danger,
    fontSize: 14,
    lineHeight: 20,
    marginBottom: spacing.md,
    textAlign: 'center',
  },
  safetyActions: {
    flexDirection: 'row',
    gap: spacing.sm,
    marginTop: spacing.sm,
    width: '100%',
  },
  safetyButton: {
    alignItems: 'center',
    borderColor: colors.glassBorder,
    borderRadius: 14,
    borderWidth: StyleSheet.hairlineWidth,
    flex: 1,
    justifyContent: 'center',
    minHeight: 48,
  },
  safetyButtonPressed: {
    opacity: 0.74,
  },
  safetyButtonLabel: {
    color: colors.text,
    fontSize: 15,
    fontWeight: '700',
  },
  blockButton: {
    borderColor: colors.danger,
  },
  blockButtonLabel: {
    color: colors.danger,
    fontSize: 15,
    fontWeight: '700',
  },
  });
}
