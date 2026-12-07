import { useEffect, useRef, useState } from 'react';
import {
  ActivityIndicator,
  Image,
  Pressable,
  StyleSheet,
  Text,
  TextInput,
  View,
} from 'react-native';

import { useI18n } from '../../../localization/I18nProvider';
import { spacing, type AppColors } from '../../../theme/theme';
import { useTheme, useThemedStyles } from '../../../theme/ThemeProvider';
import { PrimaryButton } from '../../../ui/PrimaryButton';
import { Icon } from '../../../ui/Icon';
import { authErrorKey } from '../../auth/authError';
import { useSession } from '../../auth/session/useSession';
import { AccountScreenLayout, useAccountStyles } from '../../account/components/AccountScreenLayout';
import { getMyProfile, updateMyProfile, updateUsername } from '../../account/api/accountApi';
import {
  avatarEmoji,
  builtInAvatarRefs,
  uploadedAvatarUrl,
  type BuiltInAvatarRef,
} from '../avatar';
import { DISPLAY_NAME_MAX_LENGTH, isValidDisplayName } from '../displayName';
import { pickChatPhoto, type PickedChatAttachment } from '../../chats/media/mediaClient';
import { uploadProfileAvatar } from '../api/profileAvatarApi';

const usernamePattern = /^[A-Za-z0-9]{3,32}$/;

export function ProfileEditScreen() {
  const { session, updateSessionUser } = useSession();
  const { t } = useI18n();
  const { colors, sharedStyles } = useTheme();
  const accountStyles = useAccountStyles();
  const styles = useThemedStyles(createStyles);
  const [displayName, setDisplayName] = useState(session?.user.displayName ?? '');
  const [username, setUsername] = useState(session?.user.username ?? '');
  const [phone, setPhone] = useState(session?.user.optionalPhone ?? '');
  const [phonePublic, setPhonePublic] = useState(session?.user.phonePublic ?? false);
  const [avatarRef, setAvatarRef] = useState<BuiltInAvatarRef | null>(
    builtInAvatarRefs.find(item => item === session?.user.avatarRef) ?? null,
  );
  const [uploadedAvatar, setUploadedAvatar] = useState(() =>
    uploadedAvatarUrl(session?.user.avatarType, session?.user.avatarRef),
  );
  const [pickedAvatar, setPickedAvatar] = useState<PickedChatAttachment | null>(null);
  const [error, setError] = useState('');
  const [status, setStatus] = useState('');
  const [isPickingAvatar, setIsPickingAvatar] = useState(false);
  const [isSaving, setIsSaving] = useState(false);
  const avatarSelectionChanged = useRef(false);

  useEffect(() => {
    getMyProfile()
      .then(user => {
        setDisplayName(user.displayName ?? '');
        setUsername(user.username ?? '');
        setPhone(user.optionalPhone ?? '');
        setPhonePublic(user.phonePublic ?? false);
        if (!avatarSelectionChanged.current) {
          setAvatarRef(builtInAvatarRefs.find(item => item === user.avatarRef) ?? null);
          setUploadedAvatar(uploadedAvatarUrl(user.avatarType, user.avatarRef));
          setPickedAvatar(null);
        }
      })
      .catch(nextError => setError(t(authErrorKey(nextError))));
  }, [t]);

  async function pickAvatar(): Promise<void> {
    if (isPickingAvatar || isSaving) {
      return;
    }

    setError('');
    setIsPickingAvatar(true);
    try {
      const attachment = await pickChatPhoto();
      if (attachment) {
        avatarSelectionChanged.current = true;
        setAvatarRef(null);
        setPickedAvatar(attachment);
      }
    } catch (nextError) {
      setError(t(authErrorKey(nextError)));
    } finally {
      setIsPickingAvatar(false);
    }
  }

  async function saveProfile(): Promise<void> {
    if (isSaving || isPickingAvatar || !session) {
      return;
    }

    if (!isValidDisplayName(displayName)) {
      setError(t('validationDisplayName'));
      return;
    }

    if (!usernamePattern.test(username.trim())) {
      setError(t('validationUsername'));
      return;
    }

    setError('');
    setStatus('');
    setIsSaving(true);
    try {
      const avatar = pickedAvatar
        ? { type: 'uploaded' as const, ref: await uploadProfileAvatar(pickedAvatar) }
        : avatarRef
          ? { type: 'built_in' as const, ref: avatarRef }
          : undefined;
      const profileUser = await updateMyProfile({
        displayName,
        optionalPhone: phone || null,
        phonePublic: phone.trim() ? phonePublic : false,
        ...(avatar ? { avatar } : {}),
      });
      await updateSessionUser(profileUser);
      avatarSelectionChanged.current = false;
      setAvatarRef(builtInAvatarRefs.find(item => item === profileUser.avatarRef) ?? null);
      setUploadedAvatar(uploadedAvatarUrl(profileUser.avatarType, profileUser.avatarRef));
      setPickedAvatar(null);

      const nextUser =
        username.trim() === profileUser.username
          ? profileUser
          : await updateUsername(username);

      if (nextUser !== profileUser) {
        await updateSessionUser(nextUser);
      }
      setStatus(t('profileUpdated'));
    } catch (nextError) {
      setError(t(authErrorKey(nextError)));
    } finally {
      setIsSaving(false);
    }
  }

  const avatarPreviewUri = pickedAvatar?.uri ?? (avatarRef ? null : uploadedAvatar);

  return (
    <AccountScreenLayout description={t('profileDetails')} title={t('editProfile')}>
      <View style={[sharedStyles.elevatedCard, accountStyles.card]}>
        <Text style={accountStyles.label}>{t('editAvatar')}</Text>
        <Text style={accountStyles.hint}>{t('avatarSelectionDescription')}</Text>
        <Pressable
          accessibilityHint={t('profileAvatarChooseHint')}
          accessibilityLabel={t('profileAvatarChoose')}
          accessibilityRole="button"
          accessibilityState={{ disabled: isPickingAvatar || isSaving }}
          disabled={isPickingAvatar || isSaving}
          onPress={() => {
            pickAvatar().catch(() => undefined);
          }}
          style={({ pressed }) => [
            styles.avatarPicker,
            pressed && !isPickingAvatar && !isSaving && styles.pressed,
          ]}
        >
          {isPickingAvatar ? (
            <View style={styles.avatarPlaceholder}>
              <ActivityIndicator color={colors.accent} />
            </View>
          ) : avatarPreviewUri ? (
            <Image source={{ uri: avatarPreviewUri }} style={styles.avatarPreview} />
          ) : (
            <View style={styles.avatarPlaceholder}>
              <Icon color={colors.accent} name="photo" size={22} />
            </View>
          )}
          <View style={styles.avatarPickerCopy}>
            <Text style={styles.avatarPickerTitle}>{t('profileAvatarChoose')}</Text>
            <Text numberOfLines={1} style={styles.avatarPickerDescription}>
              {pickedAvatar
                ? `${t('profileAvatarSelected')}: ${pickedAvatar.name}`
                : t('profileAvatarChooseDescription')}
            </Text>
          </View>
          <Icon color={colors.textMuted} name="chevronRight" size={20} />
        </Pressable>
        <View style={styles.avatarGrid}>
          {builtInAvatarRefs.map(ref => {
            const selected = !pickedAvatar && avatarRef === ref;
            return (
              <Pressable
                accessibilityLabel={`${t('editAvatar')} ${ref}`}
                accessibilityRole="radio"
                accessibilityState={{ selected }}
                key={ref}
                onPress={() => {
                  avatarSelectionChanged.current = true;
                  setAvatarRef(ref);
                  setPickedAvatar(null);
                }}
                style={({ pressed }) => [
                  styles.avatarOption,
                  selected && styles.avatarOptionSelected,
                  pressed && styles.pressed,
                ]}
              >
                <Text style={styles.avatarEmoji}>{avatarEmoji(ref)}</Text>
              </Pressable>
            );
          })}
        </View>

        <Text style={accountStyles.label}>{t('displayName')}</Text>
        <TextInput
          accessibilityLabel={t('displayName')}
          autoCapitalize="words"
          maxLength={DISPLAY_NAME_MAX_LENGTH}
          onChangeText={setDisplayName}
          placeholder={t('displayNamePlaceholder')}
          placeholderTextColor={colors.textFaint}
          style={accountStyles.input}
          value={displayName}
        />
        <Text style={accountStyles.hint}>{t('displayNameHint')}</Text>

        <Text style={accountStyles.label}>{t('username')}</Text>
        <TextInput
          accessibilityLabel={t('username')}
          autoCapitalize="none"
          maxLength={32}
          onChangeText={setUsername}
          placeholder={t('usernamePlaceholder')}
          placeholderTextColor={colors.textFaint}
          style={accountStyles.input}
          value={username}
        />
        <Text style={accountStyles.hint}>{t('usernameHint')}</Text>

        <Text style={accountStyles.label}>{t('phone')}</Text>
        <TextInput
          accessibilityLabel={t('phone')}
          autoComplete="tel"
          keyboardType="phone-pad"
          onChangeText={setPhone}
          placeholder={t('phonePlaceholder')}
          placeholderTextColor={colors.textFaint}
          style={accountStyles.input}
          textContentType="telephoneNumber"
          value={phone}
        />
        <Pressable
          accessibilityRole="switch"
          accessibilityState={{ checked: phonePublic, disabled: !phone.trim() }}
          disabled={!phone.trim()}
          onPress={() => setPhonePublic(current => !current)}
          style={({ pressed }) => [
            styles.visibilityRow,
            !phone.trim() && styles.disabled,
            pressed && phone.trim() && styles.pressed,
          ]}
        >
          <View style={styles.visibilityCopy}>
            <Text style={styles.visibilityTitle}>{t('phoneVisibility')}</Text>
            <Text style={styles.visibilityDescription}>{t('phoneVisibilityDescription')}</Text>
          </View>
          <View style={[styles.switchTrack, phonePublic && styles.switchTrackActive]}>
            <View style={[styles.switchThumb, phonePublic && styles.switchThumbActive]} />
          </View>
        </Pressable>

        {status ? <Text accessibilityRole="alert" style={accountStyles.success}>{status}</Text> : null}
        {error ? <Text accessibilityRole="alert" style={accountStyles.error}>{error}</Text> : null}
        <View style={styles.saveButton}>
          <PrimaryButton
            disabled={isSaving || isPickingAvatar}
            label={isSaving ? t('savingChanges') : t('saveChanges')}
            onPress={saveProfile}
          />
        </View>
      </View>
    </AccountScreenLayout>
  );
}

function createStyles(colors: AppColors) {
  return StyleSheet.create({
  avatarGrid: {
    flexDirection: 'row',
    flexWrap: 'wrap',
    gap: spacing.xs,
    marginTop: spacing.md,
  },
  avatarPicker: {
    alignItems: 'center',
    borderColor: colors.glassBorder,
    borderRadius: 14,
    borderWidth: StyleSheet.hairlineWidth,
    flexDirection: 'row',
    gap: spacing.sm,
    marginTop: spacing.md,
    minHeight: 72,
    padding: spacing.xs,
  },
  avatarPlaceholder: {
    alignItems: 'center',
    backgroundColor: colors.accentSubtle,
    borderRadius: 24,
    height: 48,
    justifyContent: 'center',
    width: 48,
  },
  avatarPreview: {
    borderRadius: 24,
    height: 48,
    width: 48,
  },
  avatarPickerCopy: {
    flex: 1,
    minWidth: 0,
  },
  avatarPickerTitle: {
    color: colors.text,
    fontSize: 14,
    fontWeight: '700',
  },
  avatarPickerDescription: {
    color: colors.textMuted,
    fontSize: 12,
    marginTop: 3,
  },
  avatarOption: {
    alignItems: 'center',
    backgroundColor: colors.input,
    borderColor: colors.glassBorder,
    borderRadius: 12,
    borderWidth: StyleSheet.hairlineWidth,
    height: 48,
    justifyContent: 'center',
    width: 48,
  },
  avatarOptionSelected: {
    backgroundColor: colors.accentSelected,
    borderColor: colors.primary,
  },
  avatarEmoji: {
    fontSize: 24,
  },
  visibilityRow: {
    alignItems: 'center',
    flexDirection: 'row',
    gap: spacing.sm,
    marginTop: spacing.md,
    minHeight: 48,
  },
  visibilityCopy: {
    flex: 1,
  },
  visibilityTitle: {
    color: colors.text,
    fontSize: 15,
    fontWeight: '600',
  },
  visibilityDescription: {
    color: colors.textMuted,
    fontSize: 13,
    lineHeight: 19,
    marginTop: 2,
  },
  switchTrack: {
    backgroundColor: colors.input,
    borderColor: colors.glassBorder,
    borderRadius: 15,
    borderWidth: StyleSheet.hairlineWidth,
    height: 30,
    justifyContent: 'center',
    padding: 3,
    width: 52,
  },
  switchTrackActive: {
    backgroundColor: colors.primaryStrong,
    borderColor: colors.primaryStrong,
  },
  switchThumb: {
    backgroundColor: colors.textFaint,
    borderRadius: 12,
    height: 22,
    width: 22,
  },
  switchThumbActive: {
    alignSelf: 'flex-end',
    backgroundColor: colors.onAccent,
  },
  saveButton: {
    marginTop: spacing.lg,
  },
  disabled: {
    opacity: 0.45,
  },
  pressed: {
    opacity: 0.76,
  },
  });
}
