"""Short sign-in IDs for the imported APF roster."""
import re

_DOMAIN = "@saath.invalid"
_SHORT_ID = re.compile(r"(?:apf26-[0-9]{3}|shabnum)")


def account_email(identifier):
    value = identifier.strip().lower()
    return value + _DOMAIN if _SHORT_ID.fullmatch(value) else value


def display_login_id(email):
    local = email.removesuffix(_DOMAIN)
    if local != email and _SHORT_ID.fullmatch(local):
        return local.upper()
    return email
