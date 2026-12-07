export const DISPLAY_NAME_MAX_LENGTH = 30;
export const DISPLAY_NAME_MIN_LENGTH = 2;

const displayNamePart = '(?:\\p{L}\\p{M}*)+';
const displayNamePattern = new RegExp(`^${displayNamePart}(?:[ '’-]${displayNamePart})*$`, 'u');

export function normalizeDisplayName(value: string): string {
  return value.trim().normalize('NFC');
}

export function isValidDisplayName(value: string): boolean {
  const normalized = normalizeDisplayName(value);
  const length = Array.from(normalized).length;

  return (
    length >= DISPLAY_NAME_MIN_LENGTH &&
    length <= DISPLAY_NAME_MAX_LENGTH &&
    displayNamePattern.test(normalized)
  );
}
