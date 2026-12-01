import hashlib
from datetime import datetime, timedelta, timezone

import bcrypt
from jose import JWTError, jwt

from app.core.config import settings


# bcrypt ne prend en compte que les 72 premiers octets du mot de passe.
BCRYPT_MAX_BYTES = 72


def hash_password(password: str) -> str:
    hashed = bcrypt.hashpw(
        password.encode("utf-8")[:BCRYPT_MAX_BYTES],
        bcrypt.gensalt(),
    )

    return hashed.decode("utf-8")


def verify_password(
    plain_password: str,
    hashed_password: str
) -> bool:
    try:
        return bcrypt.checkpw(
            plain_password.encode("utf-8")[:BCRYPT_MAX_BYTES],
            hashed_password.encode("utf-8"),
        )
    except ValueError:
        # Hash stocké invalide ou tronqué.
        return False


def create_access_token(
    user_id: str,
    role: str
) -> str:

    now = datetime.now(timezone.utc)

    expire = now + timedelta(
        minutes=settings.access_token_expire_minutes
    )

    payload = {
        "sub": user_id,
        "role": role,
        "iat": now,
        "exp": expire
    }

    return jwt.encode(
        payload,
        settings.secret_key,
        algorithm=settings.algorithm
    )


def decode_access_token(token: str) -> dict | None:
    """Retourne le payload du token, ou None s'il est invalide/expiré."""
    try:
        return jwt.decode(
            token,
            settings.secret_key,
            algorithms=[settings.algorithm]
        )
    except JWTError:
        return None


def hash_fingerprint(fingerprint_code: str) -> str:
    """Empreinte de la donnée biométrique.

    On ne stocke jamais le gabarit brut fourni par le lecteur : seule cette
    empreinte SHA-256 est enregistrée, et c'est elle qu'on compare lors de
    l'identification.
    """
    return hashlib.sha256(fingerprint_code.strip().encode("utf-8")).hexdigest()
