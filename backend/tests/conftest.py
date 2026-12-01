"""Configuration des tests unitaires.

Ces tests n'ont besoin d'aucune base de données : les dépôts (repositories)
sont remplacés par des doubles, et la session SQLAlchemy par un MagicMock.
Les variables d'environnement ci-dessous évitent de dépendre du fichier .env.
"""

import os
from unittest.mock import MagicMock

import pytest

os.environ.setdefault("DATABASE_URL", "postgresql+psycopg://test:test@localhost:5432/test")
os.environ.setdefault("SECRET_KEY", "cle-de-test-uniquement")


@pytest.fixture
def db():
    return MagicMock(name="Session")
