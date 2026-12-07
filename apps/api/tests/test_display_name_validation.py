from uuid import uuid4

import pytest

from app.domain.validators import is_valid_display_name, normalize_display_name
from app.schemas.auth import RegisterCompleteRequest
from app.schemas.users import ProfileUpdateRequest
from app.services.auth_service import AuthError, _validate_registration_request
from app.services.user_service import update_profile


@pytest.mark.parametrize('value', ['Анна-Мария', 'O’Connor', 'Ara Chat', '李 明'])
def test_display_name_accepts_letters_and_supported_separators(value: str) -> None:
    assert is_valid_display_name(value)


@pytest.mark.parametrize('value', ['', 'А', 'Анна2', 'Анна  Мария', '-Анна', 'Анна-', 'Анна🙂'])
def test_display_name_rejects_invalid_values(value: str) -> None:
    assert not is_valid_display_name(value)


def test_display_name_is_trimmed_and_normalized() -> None:
    assert normalize_display_name('  E\u0301lodie  ') == 'Élodie'


def test_registration_requires_a_valid_display_name() -> None:
    request = RegisterCompleteRequest(
        email_verification_id=uuid4(),
        display_name='Анна2',
        username='annamaria',
        password='password123',
        device_id='device-123',
        registration_country='RU',
        accepted_terms=True,
        accepted_privacy_policy=True,
    )

    with pytest.raises(AuthError, match='Имя должно содержать от 2 до 30 букв'):
        _validate_registration_request(request)


@pytest.mark.anyio
async def test_profile_update_rejects_an_invalid_display_name() -> None:
    from app.models.users import UserProfile

    profile = UserProfile(user_id=uuid4(), display_name='Анна', username='anna')

    class ProfileSession:
        async def get(self, model, _user_id):
            return profile if model is UserProfile else None

    with pytest.raises(AuthError, match='Имя должно содержать от 2 до 30 букв'):
        await update_profile(ProfileSession(), profile.user_id, ProfileUpdateRequest(display_name='Анна2'))
