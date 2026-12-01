from datetime import datetime, timedelta, timezone

from jose import jwt

from app.core.config import settings
from app.core.security import (
    create_access_token,
    decode_access_token,
    hash_fingerprint,
    hash_password,
    verify_password,
)


def test_le_mot_de_passe_est_hache_et_verifiable():
    hashed = hash_password("Secret123!")

    assert hashed != "Secret123!"
    assert verify_password("Secret123!", hashed)


def test_un_mauvais_mot_de_passe_est_refuse():
    assert not verify_password("autre", hash_password("Secret123!"))


def test_deux_hachages_du_meme_mot_de_passe_different():
    assert hash_password("Secret123!") != hash_password("Secret123!")


def test_un_hache_invalide_ne_leve_pas_d_exception():
    assert verify_password("Secret123!", "pas-un-hache-bcrypt") is False


def test_le_jeton_contient_identifiant_et_role():
    payload = decode_access_token(create_access_token("user-1", "ADMIN"))

    assert payload["sub"] == "user-1"
    assert payload["role"] == "ADMIN"


def test_un_jeton_falsifie_est_rejete():
    token = create_access_token("user-1", "ADMIN")

    assert decode_access_token(token + "x") is None


def test_un_jeton_signe_avec_une_autre_cle_est_rejete():
    token = jwt.encode({"sub": "user-1"}, "autre-cle", algorithm=settings.algorithm)

    assert decode_access_token(token) is None


def test_un_jeton_expire_est_rejete():
    expired = datetime.now(timezone.utc) - timedelta(minutes=1)
    token = jwt.encode(
        {"sub": "user-1", "exp": expired},
        settings.secret_key,
        algorithm=settings.algorithm,
    )

    assert decode_access_token(token) is None


def test_l_empreinte_est_un_sha256_deterministe():
    first = hash_fingerprint("FP-DEMO-EMP001")

    assert first == hash_fingerprint("FP-DEMO-EMP001")
    assert len(first) == 64
    assert first != "FP-DEMO-EMP001"


def test_l_empreinte_ignore_les_espaces_autour():
    assert hash_fingerprint("  FP-DEMO-EMP001\n") == hash_fingerprint("FP-DEMO-EMP001")


def test_deux_codes_differents_donnent_deux_empreintes_differentes():
    assert hash_fingerprint("FP-A") != hash_fingerprint("FP-B")
