-- Expérience 3 : vue matérialisée.
-- Une vue est recalculée à chaque requête ; une vue matérialisée stocke son résultat
-- sur le disque. Les requêtes la lisent directement, au prix d'un rafraîchissement
-- après chaque chargement de données.
-- Exécution : psql -P pager=off -d french_property_prices -f sql/optimization/03_vue_materialisee.sql

\timing on

DROP MATERIALIZED VIEW IF EXISTS analytics.vente_logement_mv CASCADE;

-- Coût de création (= coût d'un calcul complet de la vue)
CREATE MATERIALIZED VIEW analytics.vente_logement_mv AS
SELECT * FROM analytics.vente_logement;

COMMENT ON MATERIALIZED VIEW analytics.vente_logement_mv IS
    'Copie stockée de analytics.vente_logement ; à rafraîchir après chaque chargement';
ANALYZE analytics.vente_logement_mv;

SELECT count(*) AS nb_lignes,
       pg_size_pretty(pg_relation_size('analytics.vente_logement_mv')) AS taille
FROM analytics.vente_logement_mv;

-- Coût d'un rafraîchissement
REFRESH MATERIALIZED VIEW analytics.vente_logement_mv;

\set source analytics.vente_logement_mv
\ir requetes_test.sql
