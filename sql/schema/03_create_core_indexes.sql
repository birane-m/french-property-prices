-- Index secondaires du schéma core (clés étrangères).
-- PostgreSQL indexe automatiquement les clés primaires, pas les clés étrangères.
-- Ces index n'accélèrent pas les analyses (voir docs/optimisation.md), mais ils servent
-- à consulter le détail d'une vente et à supprimer une vente avec ses locaux en cascade.
-- À exécuter après le remplissage de core (créer les index après le chargement est plus
-- rapide que d'insérer des millions de lignes dans des tables déjà indexées).
-- Exécution : psql -d french_property_prices -f sql/schema/03_create_core_indexes.sql

CREATE INDEX IF NOT EXISTS local_id_vente_idx      ON core.local (id_vente);
CREATE INDEX IF NOT EXISTS local_id_parcelle_idx   ON core.local (id_parcelle);
CREATE INDEX IF NOT EXISTS terrain_id_vente_idx    ON core.terrain (id_vente);
CREATE INDEX IF NOT EXISTS terrain_id_parcelle_idx ON core.terrain (id_parcelle);
CREATE INDEX IF NOT EXISTS parcelle_commune_idx    ON core.parcelle (code_commune);

ANALYZE core.local, core.terrain, core.parcelle;
