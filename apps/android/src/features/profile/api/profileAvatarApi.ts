import {
  uploadAvatar,
  type ChatAttachmentUpload,
} from '../../chats/api/chatApi';
import {
  toUploadedAvatarReference,
  type UploadedAvatarReference,
} from '../../account/api/accountApi';
import type { PickedChatAttachment } from '../../chats/media/mediaClient';

function avatarUpload(attachment: PickedChatAttachment): ChatAttachmentUpload {
  return {
    uri: attachment.uri,
    name: attachment.name,
    mimeType: attachment.mimeType,
  };
}

export async function uploadProfileAvatar(
  attachment: PickedChatAttachment,
): Promise<UploadedAvatarReference> {
  const upload = await uploadAvatar(avatarUpload(attachment));
  return toUploadedAvatarReference(upload.media_url);
}
