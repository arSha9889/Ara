import type { ForwardedRef, ReactNode } from 'react';
import { act, create } from 'react-test-renderer';
import { PermissionsAndroid } from 'react-native';

import {
  markMessagesRead,
  sendMediaMessage,
  sendStickerMessage,
  sendTextMessage,
  togglePinMessage,
  uploadChatAttachment,
  type ChatMessage,
} from '../src/features/chats/api/chatApi';
import {
  getRecentChatMedia,
  recordChatVideoNote,
  selectChatMediaFromLibrary,
} from '../src/features/chats/media/mediaClient';
import { themes } from '../src/theme/theme';

const mockGetMessages = jest.fn();
const mockGetChat = jest.fn();
const mockGetRecentChatMedia = getRecentChatMedia as jest.Mock;
const mockRecordChatVideoNote = recordChatVideoNote as jest.Mock;
const mockMarkMessagesRead = markMessagesRead as jest.Mock;
const mockRequestMultiple = PermissionsAndroid.requestMultiple as jest.Mock;
const mockSendMediaMessage = sendMediaMessage as jest.Mock;
const mockSendStickerMessage = sendStickerMessage as jest.Mock;
const mockSelectChatMediaFromLibrary = selectChatMediaFromLibrary as jest.Mock;
const mockSendTextMessage = sendTextMessage as jest.Mock;
const mockTogglePinMessage = togglePinMessage as jest.Mock;
const mockUploadChatAttachment = uploadChatAttachment as jest.Mock;
const mockStartCall = jest.fn();
const mockStartVideoCall = jest.fn();
const mockSubscribeToChat = jest.fn();
const mockSubscribeToEvents = jest.fn();
const mockClearMessageNotificationsForChat = jest.fn();
const mockDirectCall = {
  call: null,
  startCall: (...args: unknown[]) => mockStartCall(...args),
  startVideoCall: (...args: unknown[]) => mockStartVideoCall(...args),
};
const mockI18n = { language: 'ru' as const, t: (key: string) => key };
const mockRealtime = {
  send: jest.fn(),
  subscribeToChat: (...args: unknown[]) => mockSubscribeToChat(...args),
  subscribeToEvents: (...args: unknown[]) => mockSubscribeToEvents(...args),
};
const mockSession = {
  session: {
    user: {
      id: 'user-1',
    },
  },
};

jest.mock('react-native', () => {
  const React = jest.requireActual('react');

  class MockAnimatedValue {
    interpolate = jest.fn(() => this);
    setValue = jest.fn();
    stopAnimation = jest.fn();

    constructor(_value: number) {}
  }

  const animation = () => ({ start: jest.fn(), stop: jest.fn() });
  const FlatList = React.forwardRef(
    (
      props: {
        data?: unknown[];
        ListEmptyComponent?: ReactNode;
        renderItem?: (input: { item: unknown; index: number }) => ReactNode;
      },
      ref: ForwardedRef<{ scrollToEnd(): void; scrollToIndex(): void }>,
    ) => {
      React.useImperativeHandle(ref, () => ({
        scrollToEnd: () => undefined,
        scrollToIndex: () => undefined,
      }));
      const children = props.renderItem
        ? props.data?.map((item, index) =>
            React.createElement(
              React.Fragment,
              { key: (item as { id?: string }).id ?? index },
              props.renderItem?.({ item, index }),
            ),
          )
        : props.ListEmptyComponent;

      return React.createElement('FlatList', props, children);
    },
  );

  return {
    AccessibilityInfo: {
      addEventListener: jest.fn(() => ({ remove: jest.fn() })),
      isReduceMotionEnabled: jest.fn().mockResolvedValue(true),
    },
    ActivityIndicator: 'ActivityIndicator',
    Alert: { alert: jest.fn() },
    Animated: {
      Value: MockAnimatedValue,
      View: 'AnimatedView',
      delay: animation,
      loop: animation,
      parallel: animation,
      sequence: animation,
      stagger: animation,
      timing: animation,
    },
    AppState: {
      addEventListener: jest.fn(() => ({ remove: jest.fn() })),
    },
    FlatList,
    Image: 'Image',
    KeyboardAvoidingView: 'KeyboardAvoidingView',
    Modal: 'Modal',
    PermissionsAndroid: {
      PERMISSIONS: {
        CAMERA: 'CAMERA',
        READ_EXTERNAL_STORAGE: 'READ_EXTERNAL_STORAGE',
        READ_MEDIA_IMAGES: 'READ_MEDIA_IMAGES',
        READ_MEDIA_VIDEO: 'READ_MEDIA_VIDEO',
        READ_MEDIA_VISUAL_USER_SELECTED: 'READ_MEDIA_VISUAL_USER_SELECTED',
        RECORD_AUDIO: 'RECORD_AUDIO',
      },
      RESULTS: { GRANTED: 'granted' },
      request: jest.fn(),
      requestMultiple: jest.fn(),
    },
    Platform: {
      OS: 'android',
      Version: 35,
      select: (options: Record<string, unknown>) => options.android ?? options.default,
    },
    Pressable: 'Pressable',
    ScrollView: 'ScrollView',
    StyleSheet: {
      create: <T extends object>(styles: T) => styles,
      hairlineWidth: 1,
    },
    Text: 'Text',
    TextInput: 'TextInput',
    View: 'View',
  };
});

jest.mock('@react-navigation/native', () => ({
  useFocusEffect: () => undefined,
}));

jest.mock('../src/features/auth/authError', () => ({
  authErrorKey: () => 'error',
}));

jest.mock('../src/features/auth/session/useSession', () => ({
  useSession: () => mockSession,
}));

jest.mock('../src/features/chats/api/chatApi', () => ({
  deleteMessage: jest.fn(),
  editTextMessage: jest.fn(),
  getChat: (...args: unknown[]) => mockGetChat(...args),
  getMessage: jest.fn(),
  getMessages: (...args: unknown[]) => mockGetMessages(...args),
  markMessagesRead: jest.fn(),
  sendMediaMessage: jest.fn(),
  sendStickerMessage: jest.fn(),
  sendTextMessage: jest.fn(),
  toggleMessageReaction: jest.fn(),
  togglePinMessage: jest.fn(),
  uploadChatAttachment: jest.fn(),
}));

jest.mock('../src/features/chats/components/ChatAttachmentContent', () => ({
  ChatFileAttachment: 'ChatFileAttachment',
  ChatPhotoAttachment: 'ChatPhotoAttachment',
  ChatVideoAttachment: 'ChatVideoAttachment',
  ChatVideoNoteAttachment: 'ChatVideoNoteAttachment',
  ChatVoiceAttachment: 'ChatVoiceAttachment',
}));

jest.mock('../src/features/chats/components/ChatAvatar', () => ({
  ChatAvatar: 'ChatAvatar',
}));

jest.mock('../src/features/chats/media/mediaClient', () => ({
  cancelChatVoiceRecording: jest.fn(),
  discardChatAttachmentDraft: jest.fn().mockResolvedValue(undefined),
  getRecentChatMedia: jest.fn(),
  pickChatDocument: jest.fn(),
  pickChatPhoto: jest.fn(),
  pickChatVideo: jest.fn(),
  recordChatVideoNote: jest.fn(),
  selectChatMediaFromLibrary: jest.fn(),
  startChatVoiceRecording: jest.fn(),
  stopChatVoiceRecording: jest.fn(),
}));

jest.mock('../src/features/chats/messageState', () => ({
  mergeChatMessages: (_current: unknown[], next: unknown[]) => next,
  upsertChatMessage: (current: { id: string }[], message: { id: string }) => [
    ...current.filter(item => item.id !== message.id),
    message,
  ],
}));

jest.mock('../src/features/calls/DirectCallProvider', () => ({
  useDirectCall: () => mockDirectCall,
}));

jest.mock('../src/features/notifications/pushClient', () => ({
  clearMessageNotificationsForChat: (...args: unknown[]) =>
    mockClearMessageNotificationsForChat(...args),
}));

jest.mock('../src/features/realtime/RealtimeProvider', () => ({
  useRealtime: () => mockRealtime,
}));

jest.mock('../src/features/safety/api/safetyApi', () => ({
  blockUser: jest.fn(),
}));

jest.mock('../src/features/safety/components/ReportUserSheet', () => ({
  ReportUserSheet: 'ReportUserSheet',
}));

jest.mock('../src/localization/I18nProvider', () => ({
  useI18n: () => mockI18n,
}));

jest.mock('../src/ui/AppScreen', () => ({
  AppScreen: 'AppScreen',
}));

jest.mock('../src/ui/EmptyState', () => ({
  EmptyState: 'EmptyState',
}));

jest.mock('../src/ui/Icon', () => ({
  Icon: 'Icon',
}));

jest.mock('../src/ui/IconButton', () => ({
  IconButton: 'IconButton',
}));

import { ChatScreen } from '../src/features/chats/screens/ChatScreen';

function settleAsyncWork(): Promise<void> {
  return new Promise(resolve => setTimeout(resolve, 0));
}

function flattenedStyle(style: unknown): Record<string, unknown> {
  if (Array.isArray(style)) {
    return Object.assign({}, ...style.filter(Boolean).map(flattenedStyle));
  }

  return (style ?? {}) as Record<string, unknown>;
}

function localTimestamp(year: number, month: number, day: number, hour: number, minute = 0): string {
  return new Date(year, month, day, hour, minute).toISOString();
}

function ownTextMessage(
  id: string,
  deliveryStatus: 'sent' | 'delivered' | 'read',
): ChatMessage {
  return {
    id,
    chat_id: 'chat-1',
    sender_id: 'user-1',
    author: null,
    type: 'text',
    payload: `${deliveryStatus} message`,
    media_url: null,
    media_name: null,
    media_mime_type: null,
    media_size_bytes: null,
    duration_seconds: null,
    encryption_state: 'encrypted',
    delivery_status: deliveryStatus,
    created_at: '2026-09-30T08:00:00Z',
    edited_at: null,
    deleted_at: null,
    reactions: [],
  };
}

async function renderChatScreen(messages: ChatMessage[]): Promise<ReturnType<typeof create>> {
  mockGetMessages.mockReset();
  mockGetChat.mockReset();
  mockMarkMessagesRead.mockReset();
  mockClearMessageNotificationsForChat.mockReset();
  mockGetRecentChatMedia.mockReset();
  mockRecordChatVideoNote.mockReset();
  mockRequestMultiple.mockReset();
  mockSendMediaMessage.mockReset();
  mockSendStickerMessage.mockReset();
  mockSelectChatMediaFromLibrary.mockReset();
  mockSendTextMessage.mockReset();
  mockStartCall.mockReset();
  mockStartVideoCall.mockReset();
  mockTogglePinMessage.mockReset();
  mockUploadChatAttachment.mockReset();
  mockSubscribeToChat.mockReset();
  mockSubscribeToEvents.mockReset();
  mockGetMessages.mockResolvedValue(messages);
  mockGetChat.mockResolvedValue({ pinned_message: null });
  mockMarkMessagesRead.mockResolvedValue([]);
  mockSendTextMessage.mockResolvedValue({ id: 'reply-message' });
  mockSendStickerMessage.mockResolvedValue(ownTextMessage('sticker-message', 'sent'));
  mockStartCall.mockResolvedValue(undefined);
  mockStartVideoCall.mockResolvedValue(undefined);
  mockTogglePinMessage.mockResolvedValue({ pinned_message: null, pinned_message_id: null });
  mockSubscribeToChat.mockReturnValue(() => undefined);
  mockSubscribeToEvents.mockReturnValue(() => undefined);

  let component!: ReturnType<typeof create>;
  await act(async () => {
    component = create(
      <ChatScreen
        navigation={{ goBack: jest.fn() } as never}
        route={{
          key: 'chat-1',
          name: 'Chat',
          params: {
            chatId: 'chat-1',
            peerUserId: 'peer-1',
            title: 'Peer',
          },
        } as never}
      />,
    );
    await settleAsyncWork();
  });

  return component;
}

test('clears only the current chat notifications after incoming messages are marked read', async () => {
  await renderChatScreen([{
    id: 'incoming-message-1',
    chat_id: 'chat-1',
    sender_id: 'peer-1',
    author: null,
    type: 'text',
    payload: 'Новое сообщение',
    media_url: null,
    media_name: null,
    media_mime_type: null,
    media_size_bytes: null,
    duration_seconds: null,
    encryption_state: 'plain_web_core',
    delivery_status: 'received',
    created_at: '2026-10-07T06:00:00Z',
    edited_at: null,
    deleted_at: null,
    reactions: [],
  }]);

  expect(mockMarkMessagesRead).toHaveBeenCalledWith('chat-1', ['incoming-message-1']);
  expect(mockClearMessageNotificationsForChat).toHaveBeenCalledWith('chat-1');
});

test('keeps the edit form above the Android keyboard without a bottom sheet border', async () => {
  mockGetMessages.mockReset();
  mockGetChat.mockReset();
  mockSubscribeToChat.mockReset();
  mockSubscribeToEvents.mockReset();
  mockGetMessages.mockResolvedValue([
    {
      id: 'message-1',
      chat_id: 'chat-1',
      sender_id: 'user-1',
      author: null,
      type: 'text',
      payload: 'Own message',
      media_url: null,
      media_name: null,
      media_mime_type: null,
      media_size_bytes: null,
      duration_seconds: null,
      encryption_state: 'encrypted',
      delivery_status: 'sent',
      created_at: '2026-09-30T08:00:00Z',
      edited_at: null,
      deleted_at: null,
      reactions: [],
    },
  ]);
  mockGetChat.mockResolvedValue({ pinned_message: null });
  mockSubscribeToChat.mockReturnValue(() => undefined);
  mockSubscribeToEvents.mockReturnValue(() => undefined);

  let component!: ReturnType<typeof create>;
  await act(async () => {
    component = create(
      <ChatScreen
        navigation={{ goBack: jest.fn() } as never}
        route={{
          key: 'chat-1',
          name: 'Chat',
          params: {
            chatId: 'chat-1',
            peerUserId: 'peer-1',
            title: 'Peer',
          },
        } as never}
      />,
    );
    await settleAsyncWork();
  });

  const message = component.root.findByProps({ accessibilityLabel: 'Own message' });
  act(() => {
    message.props.onLongPress();
  });

  const editLabel = component.root
    .findAllByType('Text' as never)
    .find(node => node.children.join('') === 'editMessage');
  expect(editLabel).toBeDefined();
  act(() => {
    editLabel?.parent?.props.onPress();
  });

  const messageActionsModal = component.root
    .findAllByType('Modal' as never)
    .find(node => node.props.visible);
  expect(messageActionsModal).toBeDefined();

  const keyboardAvoidingView = messageActionsModal?.findByType('KeyboardAvoidingView' as never);
  expect(keyboardAvoidingView?.props.behavior).toBe('height');
  expect(flattenedStyle(keyboardAvoidingView?.props.style)).toMatchObject({ flex: 1 });
  expect(
    messageActionsModal?.findByProps({ accessibilityLabel: 'editMessagePlaceholder' }).props.autoFocus,
  ).toBe(true);

  const sheet = messageActionsModal
    ?.findAllByType('View' as never)
    .find(node => {
      const style = flattenedStyle(node.props.style);
      return style.borderBottomWidth === 0 && style.overflow === 'hidden';
    });
  expect(sheet).toBeDefined();
  expect(flattenedStyle(sheet?.props.style)).toMatchObject({
    borderBottomWidth: 0,
    overflow: 'hidden',
  });

  await act(async () => {
    component.unmount();
  });
});

test('starts a video call from the direct chat header', async () => {
  const component = await renderChatScreen([]);
  const videoCallButton = component.root
    .findAllByType('IconButton' as never)
    .find(button => button.props.accessibilityLabel === 'callVideo');

  expect(videoCallButton).toBeDefined();
  await act(async () => {
    videoCallButton?.props.onPress();
    await settleAsyncWork();
  });

  expect(mockStartVideoCall).toHaveBeenCalledWith({
    chatId: 'chat-1',
    peerName: 'Peer',
    peerUserId: 'peer-1',
  });
});

test('calls back with the call type saved in call history', async () => {
  const component = await renderChatScreen([{
    id: 'call-history-1',
    chat_id: 'chat-1',
    sender_id: 'peer-1',
    author: null,
    type: 'call',
    payload: '{"version":1,"call_id":"call-123","call_type":"video","outcome":"cancelled"}',
    media_url: null,
    media_name: null,
    media_mime_type: null,
    media_size_bytes: null,
    duration_seconds: null,
    encryption_state: 'plain_web_core',
    delivery_status: 'received',
    created_at: '2026-10-07T06:00:00Z',
    edited_at: null,
    deleted_at: null,
    reactions: [],
  }]);
  const callbackButton = component.root
    .findAllByProps({ accessibilityLabel: 'callCallback: callVideo' })
    .find(node => node.props.accessibilityRole === 'button');

  expect(callbackButton).toBeDefined();
  expect(flattenedStyle(callbackButton?.props.style({ pressed: false }))).toMatchObject({
    minHeight: 48,
  });
  await act(async () => {
    callbackButton?.props.onPress();
    await settleAsyncWork();
  });

  expect(mockStartVideoCall).toHaveBeenCalledWith({
    chatId: 'chat-1',
    peerName: 'Peer',
    peerUserId: 'peer-1',
  });
  expect(mockStartCall).not.toHaveBeenCalled();
});

test('opens the attachment picker without an Android-unsupported dialog role', async () => {
  const component = await renderChatScreen([ownTextMessage('message-1', 'sent')]);
  const attachmentButton = component.root
    .findAllByProps({ accessibilityLabel: 'addAttachment' })
    .find(node => node.props.accessibilityRole === 'button');
  let attachmentPickerModal = component.root
    .findAllByType('Modal' as never)
    .find(modal =>
      modal
        .findAllByProps({ accessibilityLabel: 'closeAttachmentPicker' })
        .length > 0,
    );

  expect(attachmentButton).toBeDefined();
  expect(attachmentPickerModal).toBeUndefined();

  act(() => {
    attachmentButton?.props.onPress();
  });

  attachmentPickerModal = component.root
    .findAllByType('Modal' as never)
    .find(modal => modal.findAllByProps({ accessibilityLabel: 'closeAttachmentPicker' }).length > 0);
  const attachmentSheet = attachmentPickerModal?.findByProps({ accessibilityViewIsModal: true });
  expect(attachmentPickerModal?.props.visible).toBe(true);
  expect(attachmentSheet?.props.accessibilityViewIsModal).toBe(true);
  expect(attachmentSheet?.props.accessibilityRole).toBeUndefined();

  await act(async () => {
    component.unmount();
  });
});

test('selects an item from the internal media library into a private draft', async () => {
  const libraryItem = {
    uri: 'content://media/external/file/4',
    name: 'photo.jpg',
    mimeType: 'image/jpeg',
    sizeBytes: 2_048,
  };
  const draft = {
    ...libraryItem,
    uri: 'file:///cache/arachat-media/drafts/photo.jpg',
  };
  const component = await renderChatScreen([ownTextMessage('message-1', 'sent')]);
  mockRequestMultiple.mockResolvedValue({
    READ_MEDIA_IMAGES: 'granted',
    READ_MEDIA_VIDEO: 'granted',
    READ_MEDIA_VISUAL_USER_SELECTED: 'granted',
  });
  mockGetRecentChatMedia.mockResolvedValue([libraryItem]);
  mockSelectChatMediaFromLibrary.mockResolvedValue(draft);

  act(() => {
    component.root
      .findAllByProps({ accessibilityLabel: 'addAttachment' })
      .find(node => node.props.accessibilityRole === 'button')
      ?.props.onPress();
  });
  await act(async () => {
    component.root
      .findAllByProps({ accessibilityLabel: 'attachmentMedia' })
      .find(node => node.props.accessibilityRole === 'button')
      ?.props.onPress();
    await settleAsyncWork();
  });

  expect(mockRequestMultiple).toHaveBeenCalledWith([
    'READ_MEDIA_IMAGES',
    'READ_MEDIA_VIDEO',
    'READ_MEDIA_VISUAL_USER_SELECTED',
  ]);
  expect(mockGetRecentChatMedia).toHaveBeenCalledWith();
  expect(component.root.findByProps({ accessibilityLabel: 'chatPhoto' })).toBeDefined();

  await act(async () => {
    component.root.findByProps({ accessibilityLabel: 'chatPhoto' }).props.onPress();
    await settleAsyncWork();
  });

  expect(mockSelectChatMediaFromLibrary).toHaveBeenCalledWith(libraryItem.uri);
  expect(component.root.findByProps({ accessibilityLabel: 'sendAttachment' })).toBeDefined();
  expect(
    component.root.findAll(node => String(node.props.accessibilityLabel ?? '').includes('photo.jpg')),
  ).toHaveLength(0);

  await act(async () => {
    component.unmount();
  });
});

test('requests legacy media permission on Android 8 through 12', async () => {
  const { Platform } = jest.requireMock('react-native') as {
    Platform: { Version: number };
  };
  Platform.Version = 32;
  const component = await renderChatScreen([ownTextMessage('message-1', 'sent')]);
  mockRequestMultiple.mockResolvedValue({ READ_EXTERNAL_STORAGE: 'granted' });
  mockGetRecentChatMedia.mockResolvedValue([]);

  act(() => {
    component.root
      .findAllByProps({ accessibilityLabel: 'addAttachment' })
      .find(node => node.props.accessibilityRole === 'button')
      ?.props.onPress();
  });
  await act(async () => {
    component.root
      .findAllByProps({ accessibilityLabel: 'attachmentMedia' })
      .find(node => node.props.accessibilityRole === 'button')
      ?.props.onPress();
    await settleAsyncWork();
  });

  expect(mockRequestMultiple).toHaveBeenCalledWith(['READ_EXTERNAL_STORAGE']);
  expect(mockGetRecentChatMedia).toHaveBeenCalledWith();

  await act(async () => {
    component.unmount();
  });
  Platform.Version = 35;
});

test('does not request Android 14 partial-media permission on Android 13', async () => {
  const { Platform } = jest.requireMock('react-native') as {
    Platform: { Version: number };
  };
  Platform.Version = 33;
  const component = await renderChatScreen([ownTextMessage('message-1', 'sent')]);
  mockRequestMultiple.mockResolvedValue({
    READ_MEDIA_IMAGES: 'granted',
    READ_MEDIA_VIDEO: 'granted',
  });
  mockGetRecentChatMedia.mockResolvedValue([]);

  act(() => {
    component.root
      .findAllByProps({ accessibilityLabel: 'addAttachment' })
      .find(node => node.props.accessibilityRole === 'button')
      ?.props.onPress();
  });
  await act(async () => {
    component.root
      .findAllByProps({ accessibilityLabel: 'attachmentMedia' })
      .find(node => node.props.accessibilityRole === 'button')
      ?.props.onPress();
    await settleAsyncWork();
  });

  expect(mockRequestMultiple).toHaveBeenCalledWith([
    'READ_MEDIA_IMAGES',
    'READ_MEDIA_VIDEO',
  ]);
  expect(mockGetRecentChatMedia).toHaveBeenCalledWith();

  await act(async () => {
    component.unmount();
  });
  Platform.Version = 35;
});

test('opens explicit voice and video-note choices from one recording control', async () => {
  const component = await renderChatScreen([ownTextMessage('message-1', 'sent')]);
  const recordButton = component.root
    .findAllByProps({ accessibilityLabel: 'recordMessage' })
    .find(node => node.props.accessibilityRole === 'button');
  let recordingPickerModal = component.root
    .findAllByType('Modal' as never)
    .find(modal =>
      modal
        .findAllByProps({ accessibilityLabel: 'closeRecordingPicker' })
        .length > 0,
    );

  expect(recordButton).toBeDefined();
  expect(recordingPickerModal).toBeUndefined();

  act(() => {
    recordButton?.props.onPress();
  });

  recordingPickerModal = component.root
    .findAllByType('Modal' as never)
    .find(modal => modal.findAllByProps({ accessibilityLabel: 'closeRecordingPicker' }).length > 0);
  expect(recordingPickerModal?.props.visible).toBe(true);
  const recordingSheet = recordingPickerModal?.findByProps({ accessibilityViewIsModal: true });
  expect(recordingSheet?.findByProps({ accessibilityLabel: 'attachmentVoice' })).toBeDefined();
  expect(recordingSheet?.findByProps({ accessibilityLabel: 'attachmentVideoNote' })).toBeDefined();

  await act(async () => {
    component.unmount();
  });
});

test('uploads a recorded video note and sends it with its type and duration', async () => {
  const draft = {
    uri: 'file:///cache/arachat-media/drafts/video-note.mp4',
    name: 'video-note.mp4',
    mimeType: 'video/mp4',
    sizeBytes: 8_192,
    messageType: 'video_note' as const,
    durationSeconds: 12,
  };
  const upload = {
    media_url: '/api/media/23e3f4d5-6fd3-423e-b310-7b0fdf8f7359',
    media_name: 'video-note.mp4',
    media_mime_type: 'video/mp4',
    media_size_bytes: 8_192,
    suggested_message_type: 'video',
  };
  const component = await renderChatScreen([ownTextMessage('message-1', 'sent')]);
  mockRequestMultiple.mockResolvedValue({ CAMERA: 'granted', RECORD_AUDIO: 'granted' });
  mockRecordChatVideoNote.mockResolvedValue(draft);
  mockUploadChatAttachment.mockResolvedValue(upload);
  mockSendMediaMessage.mockResolvedValue({ id: 'video-note-message' });

  act(() => {
    component.root
      .findAllByProps({ accessibilityLabel: 'recordMessage' })
      .find(node => node.props.accessibilityRole === 'button')
      ?.props.onPress();
  });
  await act(async () => {
    component.root.findByProps({ accessibilityLabel: 'attachmentVideoNote' }).props.onPress();
    await settleAsyncWork();
  });

  expect(mockRequestMultiple).toHaveBeenCalledWith(['CAMERA', 'RECORD_AUDIO']);
  expect(mockRecordChatVideoNote).toHaveBeenCalledWith();

  await act(async () => {
    component.root.findByProps({ accessibilityLabel: 'sendAttachment' }).props.onPress();
    await settleAsyncWork();
  });

  expect(mockUploadChatAttachment).toHaveBeenCalledWith(draft);
  expect(mockSendMediaMessage).toHaveBeenCalledWith('chat-1', upload, '', {
    durationSeconds: 12,
    type: 'video_note',
    replyToMessageId: undefined,
  });

  await act(async () => {
    component.unmount();
  });
});

test('distinguishes sent, delivered, and read message statuses', async () => {
  const component = await renderChatScreen([
    ownTextMessage('message-sent', 'sent'),
    ownTextMessage('message-delivered', 'delivered'),
    ownTextMessage('message-read', 'read'),
  ]);

  const sent = component.root.findByProps({ accessibilityLabel: 'messageSent' });
  const delivered = component.root.findByProps({ accessibilityLabel: 'messageDelivered' });
  const read = component.root.findByProps({ accessibilityLabel: 'messageRead' });

  expect(sent.children).toEqual(['✓']);
  expect(flattenedStyle(sent.props.style).color).toBe(themes.dark.onAccentFaint);
  expect(delivered.children).toEqual(['✓✓']);
  expect(flattenedStyle(delivered.props.style).color).toBe(themes.dark.onAccentFaint);
  expect(read.children).toEqual(['✓✓']);
  expect(flattenedStyle(read.props.style).color).toBe(themes.dark.deliveryRead);

  await act(async () => {
    component.unmount();
  });
});

test('configures date headers and separators for messages from different days', async () => {
  const first = {
    ...ownTextMessage('message-day-one', 'sent'),
    created_at: localTimestamp(2026, 9, 20, 10),
  };
  const second = {
    ...ownTextMessage('message-day-two', 'sent'),
    created_at: localTimestamp(2026, 9, 21, 10),
  };
  const component = await renderChatScreen([first, second]);
  const list = component.root.findByType('FlatList' as never);
  const separator = list.props.ItemSeparatorComponent({
    leadingItem: first,
  }) as { props: { label: string } };

  expect(list.props.ListHeaderComponent.props.label).toBeTruthy();
  expect(separator.props.label).toBeTruthy();

  await act(async () => {
    component.unmount();
  });
});

test('sends a text reply with the selected source message ID', async () => {
  const component = await renderChatScreen([ownTextMessage('message-1', 'sent')]);
  const message = component.root.findByProps({ accessibilityLabel: 'sent message' });

  act(() => {
    message.props.onLongPress();
  });
  act(() => {
    component.root.findByProps({ accessibilityLabel: 'replyMessage' }).props.onPress();
  });
  act(() => {
    component.root
      .findByProps({ accessibilityLabel: 'messageInputPlaceholder' })
      .props.onChangeText('Ответ');
  });

  await act(async () => {
    component.root.findByProps({ accessibilityLabel: 'sendMessage' }).props.onPress();
    await settleAsyncWork();
  });

  expect(mockSendTextMessage).toHaveBeenCalledWith('chat-1', 'Ответ', {
    replyToMessageId: 'message-1',
  });

  await act(async () => {
    component.unmount();
  });
});

test('opens the sticker picker and sends the selected sticker through the chat endpoint', async () => {
  const component = await renderChatScreen([]);

  act(() => {
    component.root.findByProps({ accessibilityLabel: 'openStickers' }).props.onPress();
  });
  await act(async () => {
    component.root.findAllByProps({ accessibilityLabel: 'sendSticker' })[0].props.onPress();
    await settleAsyncWork();
  });

  expect(mockSendStickerMessage).toHaveBeenCalledWith('chat-1', 'ara-alt', {
    replyToMessageId: undefined,
  });

  await act(async () => {
    component.unmount();
  });
});

test('uses a friendly attachment label in a reply instead of the technical file name', async () => {
  const technicalVoiceName = 'voice-1791120270447.m4a';
  const voiceMessage: ChatMessage = {
    ...ownTextMessage('voice-message', 'sent'),
    type: 'voice',
    payload: '',
    media_url: '/api/media/voice-message',
    media_name: technicalVoiceName,
    media_mime_type: 'audio/mp4',
    media_size_bytes: 12_288,
    duration_seconds: 9,
  };
  const component = await renderChatScreen([voiceMessage]);
  const message = component.root.findByProps({ accessibilityLabel: 'chatVoice' });

  act(() => {
    message.props.onLongPress();
  });
  act(() => {
    component.root.findByProps({ accessibilityLabel: 'replyMessage' }).props.onPress();
  });

  expect(component.root.findByProps({ children: 'chatVoice' })).toBeDefined();
  expect(() => component.root.findByProps({ children: technicalVoiceName })).toThrow();

  await act(async () => {
    component.unmount();
  });
});

test('renders a known sticker image instead of its technical ID', async () => {
  const stickerMessage: ChatMessage = {
    ...ownTextMessage('sticker-message', 'sent'),
    payload: 'ara-new-year-greetings',
    type: 'sticker',
  };
  const component = await renderChatScreen([stickerMessage]);

  expect(component.root.findByProps({ accessibilityLabel: 'stickerNewYearGreetings' })).toBeDefined();
  expect(component.root.findAllByType('Image' as never)).toHaveLength(1);
  expect(
    component.root
      .findAllByType('Text' as never)
      .some(node => node.children.join('') === 'ara-new-year-greetings'),
  ).toBe(false);

  await act(async () => {
    component.unmount();
  });
});

test('pins a message from its action sheet', async () => {
  const component = await renderChatScreen([ownTextMessage('message-1', 'sent')]);
  mockTogglePinMessage.mockResolvedValue({
    pinned_message_id: 'message-1',
    pinned_message: {
      id: 'message-1',
      sender_id: 'user-1',
      type: 'text',
      payload: 'sent message',
      media_name: null,
      created_at: '2026-09-30T08:00:00Z',
    },
  });
  const message = component.root.findByProps({ accessibilityLabel: 'sent message' });

  act(() => {
    message.props.onLongPress();
  });
  await act(async () => {
    component.root.findByProps({ accessibilityLabel: 'pinMessage' }).props.onPress();
    await settleAsyncWork();
  });

  expect(mockTogglePinMessage).toHaveBeenCalledWith('chat-1', 'message-1');
  expect(component.root.findByProps({ accessibilityLabel: 'pinnedMessage: youPrefix. sent message' })).toBeDefined();

  await act(async () => {
    component.unmount();
  });
});
