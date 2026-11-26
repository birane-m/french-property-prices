-- Expérience 2 : index sur les clés étrangères des tables de core.
-- PostgreSQL indexe automatiquement les clés primaires, mais pas les clés étrangères.
-- On mesure leur effet sur les mêmes requêtes que l'expérience 1.
-- Exécution : psql -P pager=off -d french_property_prices -f sql/optimization/02_index_cles_etrangeres.sql

\timing on

CREATE INDEX IF NOT EXISTS local_id_vente_idx      ON core.local (id_vente);
CREATE INDEX IF NOT EXISTS local_id_parcelle_idx   ON core.local (id_parcelle);
CREATE INDEX IF NOT EXISTS terrain_id_vente_idx    ON core.terrain (id_vente);
CREATE INDEX IF NOT EXISTS terrain_id_parcelle_idx ON core.terrain (id_parcelle);
CREATE INDEX IF NOT EXISTS parcelle_commune_idx    ON core.parcelle (code_commune);
ANALYZE core.local, core.terrain, core.parcelle;

-- Taille des index créés
SELECT indexrelid::regclass AS index_cree,
       pg_size_pretty(pg_relation_size(indexrelid)) AS taille
FROM pg_index
WHERE indexrelid::regclass::text IN ('core.local_id_vente_idx', 'core.local_id_parcelle_idx',
      'core.terrain_id_vente_idx', 'core.terrain_id_parcelle_idx', 'core.parcelle_commune_idx');

\set source analytics.vente_logement
\ir requetes_test.sql
