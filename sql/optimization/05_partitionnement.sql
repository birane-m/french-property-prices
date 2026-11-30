-- Expérience 5 : partitionnement par année.
-- La table est découpée en une partition par année. Une requête qui filtre sur l'année
-- ne lit que la partition concernée (élagage des partitions, ou « partition pruning »).
-- L'expérience porte sur une copie de la vue matérialisée, supprimée à la fin du script.
-- Exécution : psql -P pager=off -d french_property_prices -f sql/optimization/05_partitionnement.sql

\timing on

DROP TABLE IF EXISTS analytics.vente_logement_part;

CREATE TABLE analytics.vente_logement_part (LIKE analytics.vente_logement_mv)
PARTITION BY LIST (annee);

CREATE TABLE analytics.vente_logement_part_2021 PARTITION OF analytics.vente_logement_part FOR VALUES IN (2021);
CREATE TABLE analytics.vente_logement_part_2022 PARTITION OF analytics.vente_logement_part FOR VALUES IN (2022);
CREATE TABLE analytics.vente_logement_part_2023 PARTITION OF analytics.vente_logement_part FOR VALUES IN (2023);
CREATE TABLE analytics.vente_logement_part_2024 PARTITION OF analytics.vente_logement_part FOR VALUES IN (2024);
CREATE TABLE analytics.vente_logement_part_2025 PARTITION OF analytics.vente_logement_part FOR VALUES IN (2025);
CREATE TABLE analytics.vente_logement_part_2026 PARTITION OF analytics.vente_logement_part FOR VALUES IN (2026);

INSERT INTO analytics.vente_logement_part SELECT * FROM analytics.vente_logement_mv;
ANALYZE analytics.vente_logement_part;

-- Filtre sur l'année : sans partitionnement (vue matérialisée, sans index sur l'année seule)
EXPLAIN (ANALYZE, BUFFERS)
SELECT type_bien, count(*), percentile_cont(0.5) WITHIN GROUP (ORDER BY prix_m2)
FROM analytics.vente_logement_mv
WHERE annee = 2025 AND NOT aberrant
GROUP BY type_bien;

-- Même requête sur la table partitionnée : seule la partition 2025 doit être lue
EXPLAIN (ANALYZE, BUFFERS)
SELECT type_bien, count(*), percentile_cont(0.5) WITHIN GROUP (ORDER BY prix_m2)
FROM analytics.vente_logement_part
WHERE annee = 2025 AND NOT aberrant
GROUP BY type_bien;

-- Supprimer une année entière : une opération instantanée sur une partition
-- (démonstration dans une transaction annulée)
BEGIN;
ALTER TABLE analytics.vente_logement_part DETACH PARTITION analytics.vente_logement_part_2021;
ROLLBACK;

-- Fin de l'expérience : la table partitionnée n'est pas conservée (docs/optimisation.md)
DROP TABLE analytics.vente_logement_part;
