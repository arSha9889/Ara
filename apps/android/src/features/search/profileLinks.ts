const PUBLIC_PROFILE_HOST = 'https://aramsg.ru';
const USERNAME_PATTERN = /^[A-Za-z0-9]{3,32}$/;

export function publicProfileUrl(username: string | undefined): string | null {
  const normalizedUsername = username?.trim();

  if (!normalizedUsername || !USERNAME_PATTERN.test(normalizedUsername)) {
    return null;
  }

  return `${PUBLIC_PROFILE_HOST}/u/${encodeURIComponent(normalizedUsername)}`;
}

export function publicProfileUsernameFromUrl(url: string | null | undefined): string | null {
  if (!url) {
    return null;
  }

  try {
    const parsedUrl = new URL(url);
    const match = /^\/u\/([A-Za-z0-9]{3,32})\/?$/.exec(parsedUrl.pathname);

    if (parsedUrl.protocol !== 'https:' || parsedUrl.host !== 'aramsg.ru' || !match) {
      return null;
    }

    return match[1];
  } catch {
    return null;
  }
}
