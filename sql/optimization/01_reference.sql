-- Expérience 1 : mesure de référence, sur la vue analytics.vente_logement,
-- avant toute optimisation.
-- Exécution : psql -P pager=off -d french_property_prices -f sql/optimization/01_reference.sql

\timing on
\set source analytics.vente_logement
\ir requetes_test.sql
