-- Expérience 4 : index sur la vue matérialisée.
-- Sans index, PostgreSQL lit toute la vue matérialisée (Seq Scan), même pour une
-- requête qui ne concerne qu'1 % des lignes. Un index lui permet de ne lire que les
-- lignes utiles.
-- Exécution : psql -P pager=off -d french_property_prices -f sql/optimization/04_index_vue_materialisee.sql

\timing on

DROP INDEX IF EXISTS analytics.vlmv_departement_annee_idx;

-- Avant : R1 sans index
EXPLAIN (ANALYZE, BUFFERS)
SELECT code_commune, count(*), percentile_cont(0.5) WITHIN GROUP (ORDER BY prix_m2)
FROM analytics.vente_logement_mv
WHERE code_departement = '75' AND annee = 2025 AND type_bien = 'Appartement' AND NOT aberrant
GROUP BY code_commune;

-- Index composite : département, puis année
CREATE INDEX vlmv_departement_annee_idx
    ON analytics.vente_logement_mv (code_departement, annee);
ANALYZE analytics.vente_logement_mv;

SELECT pg_size_pretty(pg_relation_size('analytics.vlmv_departement_annee_idx')) AS taille_index;

-- Après : R1 avec index
EXPLAIN (ANALYZE, BUFFERS)
SELECT code_commune, count(*), percentile_cont(0.5) WITHIN GROUP (ORDER BY prix_m2)
FROM analytics.vente_logement_mv
WHERE code_departement = '75' AND annee = 2025 AND type_bien = 'Appartement' AND NOT aberrant
GROUP BY code_commune;

-- Ordre des colonnes : un filtre sur l'année seule peut-il utiliser cet index ?
-- (la première colonne de l'index, le département, n'est pas filtrée)
EXPLAIN (ANALYZE, BUFFERS)
SELECT count(*)
FROM analytics.vente_logement_mv
WHERE annee = 2025;
