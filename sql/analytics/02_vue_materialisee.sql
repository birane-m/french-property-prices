-- Vue matérialisée utilisée par les analyses et le tableau de bord.
-- Choix issu de l'étude d'optimisation (docs/optimisation.md) : la vue
-- analytics.vente_logement est calculée une fois et stockée, avec un index
-- (département, année).
-- À exécuter après sql/analytics/01_vues_analytics.sql, puis après chaque chargement :
--   psql -d french_property_prices -f sql/analytics/02_vue_materialisee.sql

BEGIN;

DROP MATERIALIZED VIEW IF EXISTS analytics.vente_logement_mv CASCADE;

CREATE MATERIALIZED VIEW analytics.vente_logement_mv AS
SELECT * FROM analytics.vente_logement;

COMMENT ON MATERIALIZED VIEW analytics.vente_logement_mv IS
    'Copie stockée de analytics.vente_logement ; à recréer après chaque chargement';

CREATE INDEX vlmv_departement_annee_idx
    ON analytics.vente_logement_mv (code_departement, annee);

COMMIT;

ANALYZE analytics.vente_logement_mv;
