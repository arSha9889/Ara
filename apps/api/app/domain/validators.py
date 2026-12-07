import re
import unicodedata

USERNAME_PATTERN = re.compile(r'^[A-Za-z0-9]{3,32}$')
PASSWORD_PATTERN = re.compile(r'^[A-Za-z0-9]{5,30}$')
PIN_PATTERN = re.compile(r'^\d{4,8}$')
DISPLAY_NAME_MIN_LENGTH = 2
DISPLAY_NAME_MAX_LENGTH = 30
DISPLAY_NAME_SEPARATORS = {' ', '-', "'", '’'}


def is_valid_username(value: str) -> bool:
    return bool(USERNAME_PATTERN.fullmatch(value))


def normalize_display_name(value: str) -> str:
    return unicodedata.normalize('NFC', value.strip())


def is_valid_display_name(value: str) -> bool:
    normalized = normalize_display_name(value)
    if not DISPLAY_NAME_MIN_LENGTH <= len(normalized) <= DISPLAY_NAME_MAX_LENGTH:
        return False

    expects_letter = True
    for character in normalized:
        if character in DISPLAY_NAME_SEPARATORS:
            if expects_letter:
                return False
            expects_letter = True
        elif character.isalpha() or (unicodedata.category(character).startswith('M') and not expects_letter):
            expects_letter = False
        else:
            return False

    return not expects_letter


def is_valid_password(value: str) -> bool:
    return bool(PASSWORD_PATTERN.fullmatch(value))


def is_valid_pin(value: str) -> bool:
    return bool(PIN_PATTERN.fullmatch(value))
