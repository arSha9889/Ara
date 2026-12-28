import { useCallback, useEffect, useRef, useState } from 'react';
import { useFocusEffect, useNavigation } from '@react-navigation/native';
import type { NativeStackNavigationProp } from '@react-navigation/native-stack';
import {
  ActivityIndicator,
  FlatList,
  Pressable,
  RefreshControl,
  StyleSheet,
  Text,
  View,
} from 'react-native';

import type { RootStackParamList } from '../../../navigation/AppNavigator';
import { useSession } from '../../auth/session/useSession';
import { authErrorKey } from '../../auth/authError';
import { chatPreview, chatTitle, formatConversationTime, type ChatPresentationCopy } from '../chatPresentation';
import { getChats, type Chat } from '../api/chatApi';
import {
  applyCreatedMessageToChats,
  applyReadMessageToChats,
  removeChatById,
  upsertGroupChat,
} from '../chatRealtime';
import { radii, spacing, type AppColors } from '../../../theme/theme';
import { useTheme, useThemedStyles } from '../../../theme/ThemeProvider';
import { useI18n } from '../../../localization/I18nProvider';
import { useRealtime } from '../../realtime/RealtimeProvider';
import { AppScreen } from '../../../ui/AppScreen';
import { ChatAvatar } from '../components/ChatAvatar';
import { EmptyState } from '../../../ui/EmptyState';
import { Icon } from '../../../ui/Icon';
import { IconButton } from '../../../ui/IconButton';
import { InterfaceIcon } from '../../../ui/InterfaceIcon';
import { useAppUpdate } from '../../settings/AppUpdateProvider';
import { NewYearFabFoliage, NewYearHeaderDecoration } from '../../../ui/NewYearDecor';

function ChatSubscription({ chatId }: { chatId: string }) {
  const { subscribeToChat } = useRealtime();

  useEffect(() => subscribeToChat(chatId), [chatId, subscribeToChat]);

  return null;
}

export function ChatsScreen() {
  const { language, t } = useI18n();
  const { colors, palette, sharedStyles } = useTheme();
  const styles = useThemedStyles(createStyles);
  const { session } = useSession();
  const navigation = useNavigation<NativeStackNavigationProp<RootStackParamList>>();
  const { subscribeToEvents } = useRealtime();
  const { dismissBanner, isBannerDismissed, isUpdateAvailable, release } = useAppUpdate();
  const [chats, setChats] = useState<Chat[]>([]);
  const [error, setError] = useState('');
  const [isLoading, setIsLoading] = useState(true);
  const resyncTimer = useRef<ReturnType<typeof setTimeout> | null>(null);
  const copy: ChatPresentationCopy = {
    attachment: t('chatsAttachment'),
    call: t('call'),
    directChat: t('chatsDirectFallback'),
    file: t('chatFile'),
    groupChat: t('groupChat'),
    groupCreated: t('groupCreated'),
    groupCreatedWithMembers: t('groupCreatedWithMembers'),
    groupLifecycleFallback: t('groupLifecycleFallback'),
    groupMemberAdded: t('groupMemberAdded'),
    groupMemberJoined: t('groupMemberJoined'),
    groupMemberLeft: t('groupMemberLeft'),
    groupMemberRemoved: t('groupMemberRemoved'),
    groupMemberRoleChanged: t('groupMemberRoleChanged'),
    groupOwnershipTransferred: t('groupOwnershipTransferred'),
    groupRoleAdmin: t('groupRoleAdmin'),
    groupRoleMember: t('groupRoleMember'),
    noMessages: t('noMessages'),
    photo: t('chatPhoto'),
    savedMessages: t('chatsSavedMessages'),
    sticker: t('chatSticker'),
    youPrefix: t('youPrefix'),
    video: t('chatVideo'),
    videoNote: t('chatVideoNote'),
    voice: t('chatVoice'),
  };

  const loadChats = useCallback(async ({ showLoading = true }: { showLoading?: boolean } = {}) => {
    if (showLoading) {
      setError('');
      setIsLoading(true);
    }

    try {
      setChats(await getChats());
    } catch (nextError) {
      setError(t(authErrorKey(nextError)));
    } finally {
      if (showLoading) {
        setIsLoading(false);
      }
    }
  }, [t]);

  useFocusEffect(
    useCallback(() => {
      loadChats().catch(() => undefined);
    }, [loadChats]),
  );

  const scheduleResync = useCallback(() => {
    if (resyncTimer.current) {
      clearTimeout(resyncTimer.current);
    }

    resyncTimer.current = setTimeout(() => {
      resyncTimer.current = null;
      loadChats({ showLoading: false }).catch(() => undefined);
    }, 350);
  }, [loadChats]);

  useEffect(() => {
    return () => {
      if (resyncTimer.current) {
        clearTimeout(resyncTimer.current);
      }
    };
  }, []);

  useEffect(() => {
    return subscribeToEvents(event => {
      if (event.event === 'connection.authenticated') {
        scheduleResync();
        return;
      }

      if (event.event === 'message.created' && event.message) {
        const message = event.message;
        setChats(current => applyCreatedMessageToChats(current, message, session?.user.id));
        scheduleResync();
        return;
      }

      if (event.event === 'message.read' && event.message) {
        const message = event.message;
        setChats(current =>
          applyReadMessageToChats(current, message, event.readerId, session?.user.id),
        );
        return;
      }

      if (event.event.startsWith('group.')) {
        const isOwnAccessLoss =
          event.event === 'group.deleted' ||
          ((event.event === 'group.member_left' || event.event === 'group.member_removed') &&
            (event.memberUserId === session?.user.id || event.member?.user_id === session?.user.id));

        if (isOwnAccessLoss && event.chatId) {
          setChats(current => removeChatById(current, event.chatId!));
          return;
        }

        setChats(current => {
          const withGroup = event.chat ? upsertGroupChat(current, event.chat) : current;
          return event.message
            ? applyCreatedMessageToChats(withGroup, event.message, session?.user.id)
            : withGroup;
        });
        scheduleResync();
        return;
      }

      if (event.event === 'presence.status' && event.userId) {
        setChats(current =>
          current.map(chat => {
            const peer = chat.peer;
            if (!peer || peer.id !== event.userId) {
              return chat;
            }

            return {
              ...chat,
              peer: {
                ...peer,
                is_online: event.isOnline ?? peer.is_online,
                last_seen_at:
                  event.lastSeenAt === undefined ? peer.last_seen_at : event.lastSeenAt,
              },
            };
          }),
        );
        return;
      }

      if (event.event.startsWith('message.')) {
        scheduleResync();
      }
    });
  }, [scheduleResync, session?.user.id, subscribeToEvents]);

  function openChat(chat: Chat): void {
    if (chat.type === 'group') {
      navigation.navigate('GroupChat', {
        chatId: chat.id,
        title: chatTitle(chat, copy),
      });
      return;
    }

    navigation.navigate('Chat', {
      chatId: chat.id,
      title: chatTitle(chat, copy),
      peerUserId: chat.type === 'direct' ? chat.peer?.id : undefined,
      peerIsOnline: chat.type === 'direct' ? chat.peer?.is_online : undefined,
      peerLastSeenAt: chat.type === 'direct' ? chat.peer?.last_seen_at : undefined,
    });
  }

  function openNewChat(): void {
    navigation.navigate('MainTabs', { params: { mode: undefined }, screen: 'Search' });
  }

  function openGroupCreate(): void {
    navigation.navigate('GroupCreate');
  }

  function renderChat({ item }: { item: Chat }) {
    const title = chatTitle(item, copy);
    const preview = chatPreview(item.last_message, session?.user.id, copy);
    const avatarType =
      item.type === 'saved'
        ? session?.user.avatarType
        : item.type === 'group'
          ? 'uploaded'
          : item.peer?.avatar_type;
    const avatarRef =
      item.type === 'saved'
        ? session?.user.avatarRef
        : item.type === 'group'
          ? item.avatar_ref
          : item.peer?.avatar_ref;

    return (
      <Pressable
        accessibilityHint={preview}
        accessibilityLabel={title}
        accessibilityRole="button"
        onPress={() => openChat(item)}
        style={({ pressed }) => [
          styles.chatRow,
          palette === 'newYear' && styles.chatRowNewYear,
          item.unread_count > 0 && styles.chatRowUnread,
          pressed && styles.chatRowPressed,
        ]}
        >
        <ChatAvatar
          avatarRef={avatarRef}
          avatarType={avatarType}
          isOnline={item.type === 'direct' && item.peer?.is_online}
          label={title}
          highlighted={palette === 'newYear' && item.unread_count > 0}
          size="regular"
        />
        <View style={styles.chatCopy}>
          <View style={styles.chatHeading}>
            <Text numberOfLines={1} style={[styles.chatTitle, item.unread_count > 0 && styles.chatTitleUnread]}>{title}</Text>
            {item.last_message ? (
              <Text style={styles.chatTime}>
                {formatConversationTime(item.last_message.created_at, language)}
              </Text>
            ) : null}
          </View>
          <View style={styles.chatPreviewRow}>
            <Text numberOfLines={1} style={[styles.chatPreview, item.unread_count > 0 && styles.chatPreviewUnread]}>{preview}</Text>
            {item.unread_count > 0 ? (
              <View accessibilityLabel={`${item.unread_count}`} style={styles.unreadBadge}>
                <Text style={styles.unreadLabel}>{item.unread_count > 99 ? '99+' : item.unread_count}</Text>
              </View>
            ) : null}
          </View>
        </View>
      </Pressable>
    );
  }

  return (
    <AppScreen scroll={false} contentStyle={styles.content}>
      {chats.map(chat => <ChatSubscription chatId={chat.id} key={chat.id} />)}
      <View style={styles.heading}>
          {palette === 'newYear' ? <NewYearHeaderDecoration /> : null}
          <View style={styles.headingCopy}>
            <Text style={sharedStyles.eyebrow}>AraChat</Text>
            <Text style={sharedStyles.title}>{t('chats')}</Text>
          </View>
          <View style={styles.headingActions}>
            <IconButton
              accessibilityLabel={t('groupCreate')}
              icon="groups"
              onPress={openGroupCreate}
              size={palette === 'newYear' ? 62 : 48}
            />
            <IconButton
              accessibilityLabel={t('chatsRetry')}
              disabled={isLoading}
              icon="refresh"
              onPress={() => {
                loadChats().catch(() => undefined);
              }}
              size={palette === 'newYear' ? 62 : 48}
            />
          </View>
      </View>
      <View style={[styles.headerDivider, palette === 'newYear' && styles.headerDividerNewYear]} />

      {isUpdateAvailable && release && !isBannerDismissed ? (
        <Pressable
          accessibilityHint={t('appUpdateOpenCenterHint')}
          accessibilityLabel={`${t('appUpdateAvailable')}: ${release.latestVersionName}`}
          accessibilityRole="button"
          onPress={() => navigation.navigate('AppUpdate')}
          style={({ pressed }) => [sharedStyles.elevatedCard, styles.updateBanner, pressed && styles.updateBannerPressed]}
          testID="app-update-banner"
        >
          <InterfaceIcon color={colors.accent} name="bullhorn" size={22} />
          <View style={styles.updateBannerCopy}>
            <Text numberOfLines={1} style={styles.updateBannerTitle}>{t('appUpdateAvailable')}</Text>
            <Text numberOfLines={1} style={styles.updateBannerDescription}>
              {t('appUpdateBannerDescription')} {release.latestVersionName}
            </Text>
          </View>
          <IconButton
            accessibilityLabel={t('appUpdateDismissBanner')}
            icon="close"
            onPress={event => {
              event.stopPropagation();
              dismissBanner();
            }}
            size={48}
          />
        </Pressable>
      ) : null}

      {error ? (
        <View accessibilityRole="alert" style={[sharedStyles.glassCard, styles.errorCard]}>
          <Text style={styles.errorText}>{error}</Text>
          <Pressable
            onPress={() => {
              loadChats().catch(() => undefined);
            }}
            style={styles.retryButton}
          >
            <Text style={styles.retryLabel}>{t('chatsRetry')}</Text>
          </Pressable>
        </View>
      ) : null}

      {isLoading && chats.length === 0 ? (
        <View style={styles.loadingState}>
          <ActivityIndicator color={colors.accent} />
          <Text style={styles.loadingLabel}>{t('chatsLoading')}</Text>
        </View>
      ) : (
        <FlatList
          contentContainerStyle={chats.length === 0 ? styles.emptyList : styles.list}
          data={chats}
          keyExtractor={chat => chat.id}
          ListEmptyComponent={
            error ? undefined : <EmptyState description={t('chatsEmptyDescription')} title={t('chatsEmptyTitle')} />
          }
          refreshControl={
            <RefreshControl
              colors={[colors.accent]}
              onRefresh={() => {
                loadChats().catch(() => undefined);
              }}
              refreshing={isLoading}
              tintColor={colors.accent}
            />
          }
          renderItem={renderChat}
          showsVerticalScrollIndicator={false}
        />
      )}
      <Pressable
        accessibilityLabel={t('newChat')}
        accessibilityRole="button"
        onPress={openNewChat}
        style={({ pressed }) => [
          styles.newChatButton,
          palette === 'newYear' && styles.newChatButtonNewYear,
          pressed && styles.newChatButtonPressed,
        ]}
      >
        {palette === 'newYear' ? <NewYearFabFoliage /> : null}
        <Icon color={colors.onAccent} name="compose" size={20} />
        <Text style={styles.newChatLabel}>{t('newChat')}</Text>
      </Pressable>
    </AppScreen>
  );
}

function createStyles(colors: AppColors) {
  return StyleSheet.create({
  content: {
    paddingBottom: spacing.lg,
  },
  heading: {
    alignItems: 'center',
    flexDirection: 'row',
    justifyContent: 'space-between',
    marginBottom: spacing.md,
    minHeight: 72,
    position: 'relative',
  },
  headingCopy: {
    zIndex: 1,
  },
  headingActions: {
    flexDirection: 'row',
    gap: spacing.xs,
    zIndex: 1,
  },
  headerDivider: {
    backgroundColor: colors.divider,
    height: StyleSheet.hairlineWidth,
    marginBottom: spacing.xs,
  },
  headerDividerNewYear: {
    backgroundColor: colors.borderInteractive,
    height: 1,
    opacity: 0.9,
  },
  updateBanner: {
    alignItems: 'center',
    flexDirection: 'row',
    gap: spacing.sm,
    marginBottom: spacing.md,
    paddingLeft: spacing.md,
  },
  updateBannerPressed: {
    backgroundColor: colors.surfacePressed,
  },
  updateBannerCopy: {
    flex: 1,
    gap: 2,
  },
  updateBannerTitle: {
    color: colors.text,
    fontSize: 15,
    fontWeight: '700',
  },
  updateBannerDescription: {
    color: colors.textMuted,
    fontSize: 13,
  },
  loadingState: {
    alignItems: 'center',
    flex: 1,
    gap: spacing.sm,
    justifyContent: 'center',
  },
  loadingLabel: {
    color: colors.textMuted,
    fontSize: 15,
  },
  list: {
    paddingBottom: spacing.xxxl + spacing.xxxl,
    paddingTop: spacing.xs,
  },
  emptyList: {
    flex: 1,
  },
  chatRow: {
    alignItems: 'center',
    borderBottomColor: colors.divider,
    borderBottomWidth: StyleSheet.hairlineWidth,
    flexDirection: 'row',
    gap: spacing.sm,
    minHeight: 76,
    paddingHorizontal: 0,
    paddingVertical: spacing.sm,
  },
  chatRowUnread: {
    borderLeftColor: colors.accent,
    borderLeftWidth: 3,
    paddingLeft: spacing.xs - 3,
  },
  chatRowNewYear: {
    gap: spacing.md,
    minHeight: 102,
    paddingVertical: spacing.md,
  },
  chatRowPressed: {
    backgroundColor: colors.surfacePressed,
  },
  chatCopy: {
    flex: 1,
    gap: 3,
  },
  chatHeading: {
    alignItems: 'center',
    flexDirection: 'row',
    gap: spacing.sm,
  },
  chatTitle: {
    color: colors.text,
    flex: 1,
    fontSize: 16,
    fontWeight: '600',
  },
  chatTitleUnread: {
    color: colors.text,
  },
  chatTime: {
    color: colors.textFaint,
    fontSize: 12,
  },
  chatPreviewRow: {
    alignItems: 'center',
    flexDirection: 'row',
    gap: spacing.sm,
  },
  chatPreview: {
    color: colors.textMuted,
    flex: 1,
    fontSize: 14,
    lineHeight: 20,
  },
  chatPreviewUnread: {
    color: colors.textMuted,
    fontWeight: '600',
  },
  unreadBadge: {
    alignItems: 'center',
    backgroundColor: colors.accent,
    borderRadius: radii.compact,
    justifyContent: 'center',
    minWidth: 20,
    paddingHorizontal: 7,
    paddingVertical: 2,
  },
  unreadLabel: {
    color: colors.onAccent,
    fontSize: 12,
    fontWeight: '600',
  },
  errorCard: {
    gap: spacing.sm,
    marginBottom: spacing.md,
    padding: spacing.md,
  },
  errorText: {
    color: colors.danger,
    fontSize: 14,
    lineHeight: 20,
  },
  retryButton: {
    alignSelf: 'flex-start',
    minHeight: 48,
    justifyContent: 'center',
  },
  retryLabel: {
    color: colors.accent,
    fontSize: 15,
    fontWeight: '700',
  },
  newChatButton: {
    alignItems: 'center',
    backgroundColor: colors.accent,
    borderColor: colors.accent,
    borderRadius: radii.control,
    borderWidth: 1,
    bottom: spacing.md,
    elevation: 2,
    flexDirection: 'row',
    gap: spacing.xs,
    minHeight: 48,
    paddingHorizontal: spacing.md,
    position: 'absolute',
    right: spacing.md,
    shadowColor: colors.shadow,
    shadowOffset: { height: 2, width: 0 },
    shadowOpacity: 0.14,
    shadowRadius: 4,
  },
  newChatButtonNewYear: {
    borderColor: colors.borderInteractive,
    borderRadius: 20,
    borderWidth: 1,
    minHeight: 62,
    overflow: 'hidden',
    paddingHorizontal: spacing.lg,
    paddingRight: spacing.xxl,
  },
  newChatButtonPressed: {
    backgroundColor: colors.accentPressed,
    borderColor: colors.accentPressed,
  },
  newChatLabel: {
    color: colors.onAccent,
    fontSize: 14,
    fontWeight: '600',
  },
  });
}
