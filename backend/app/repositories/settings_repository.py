from sqlalchemy.orm import Session

from app.models.app_settings import SETTINGS_ROW_ID, AppSettings


def get(db: Session) -> AppSettings:
    """La ligne de réglages, créée à la volée si elle n'existe pas encore."""
    settings = db.get(AppSettings, SETTINGS_ROW_ID)

    if settings is None:
        settings = AppSettings(id=SETTINGS_ROW_ID)
        db.add(settings)
        db.commit()
        db.refresh(settings)

    return settings


def save(db: Session, settings: AppSettings) -> AppSettings:
    db.commit()
    db.refresh(settings)

    return settings
