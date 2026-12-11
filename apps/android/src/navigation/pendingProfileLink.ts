import { publicProfileUsernameFromUrl } from '../features/search/profileLinks';

let pendingProfileLink: string | null = null;

export function savePendingProfileLink(url: string | null | undefined): void {
  if (publicProfileUsernameFromUrl(url)) {
    pendingProfileLink = url ?? null;
  }
}

export function consumePendingProfileLink(): string | null {
  const url = pendingProfileLink;
  pendingProfileLink = null;
  return url;
}
