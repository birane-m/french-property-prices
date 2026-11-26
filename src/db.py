"""Connexion à la base PostgreSQL du projet.

Par défaut, la connexion passe par le socket local de PostgreSQL avec l'utilisateur
du système (authentification « peer ») : aucun mot de passe n'est nécessaire.
Pour une autre configuration, définir la variable d'environnement DATABASE_URL,
par exemple : postgresql+psycopg://utilisateur:motdepasse@localhost/french_property_prices
"""

import os

import pandas as pd
from sqlalchemy import create_engine, text

URL_PAR_DEFAUT = "postgresql+psycopg:///french_property_prices"


def get_engine(url=None):
    """Crée le moteur SQLAlchemy de connexion à la base."""
    return create_engine(url or os.environ.get("DATABASE_URL", URL_PAR_DEFAUT))


def lire(engine, sql, **params):
    """Exécute une requête SQL et renvoie le résultat dans un DataFrame.

    Les paramètres s'écrivent :nom dans la requête et sont passés en arguments
    nommés, ce qui évite d'insérer des valeurs dans le texte SQL.
    """
    with engine.connect() as connexion:
        return pd.read_sql(text(sql), connexion, params=params)
