-- Vues du schéma analytics : la couche d'analyse, organisée en étoile.
--   analytics.vente_logement : table centrale (une ligne par vente retenue pour le prix au m²)
--   analytics.dim_commune    : dimension géographique
-- Exécution : psql -d french_property_prices -f sql/analytics/01_vues_analytics.sql

BEGIN;

DROP VIEW IF EXISTS analytics.vente_logement, analytics.dim_commune;

-- ---------------------------------------------------------------------------
-- Dimension géographique : commune, département, zone Île-de-France
-- ---------------------------------------------------------------------------
CREATE VIEW analytics.dim_commune AS
SELECT c.code_commune,
       c.nom_commune,
       c.code_departement,
       d.zone_idf,
       (d.zone_idf IS NOT NULL) AS en_ile_de_france
FROM core.commune AS c
JOIN core.departement AS d USING (code_departement);

COMMENT ON VIEW analytics.dim_commune IS 'Communes avec leur département et leur zone Île-de-France';

-- ---------------------------------------------------------------------------
-- Table centrale : ventes d'un seul logement, avec leur prix au m²
-- ---------------------------------------------------------------------------
-- Règle du prix au m² (cahier des charges, section 3.3) :
--   - nature « Vente », sans mélange de natures ;
--   - un seul logement (appartement ou maison), dépendances admises, sans local commercial ;
--   - prix connu et surface réelle bâtie du logement strictement positive.
-- Valeurs aberrantes (point P2) : ventes hors des 1er et 99e centiles du prix au m²,
-- par département et par année. Elles restent dans la vue, signalées par « aberrant ».
CREATE VIEW analytics.vente_logement AS
WITH composition AS (
    SELECT id_vente,
           count(*) FILTER (WHERE code_type_local IN (1, 2)) AS nb_logements,
           count(*) FILTER (WHERE code_type_local = 3)      AS nb_dependances,
           count(*) FILTER (WHERE code_type_local = 4)      AS nb_commerces,
           min(id_local) FILTER (WHERE code_type_local IN (1, 2)) AS id_local_logement
    FROM core.local
    GROUP BY id_vente
),
retenue AS (
    SELECT v.id_vente,
           v.date_mutation,
           p.code_commune,
           t.libelle                     AS type_bien,
           l.surface_reelle_bati         AS surface,
           l.nombre_pieces_principales   AS nb_pieces,
           co.nb_dependances,
           v.valeur_fonciere             AS prix,
           v.valeur_fonciere / l.surface_reelle_bati AS prix_m2
    FROM core.vente AS v
    JOIN core.nature_mutation AS n USING (id_nature_mutation)
    JOIN composition AS co USING (id_vente)
    JOIN core.local AS l ON l.id_local = co.id_local_logement
    JOIN core.type_local AS t ON t.code_type_local = l.code_type_local
    JOIN core.parcelle AS p ON p.id_parcelle = l.id_parcelle
    WHERE n.libelle = 'Vente'
      AND NOT v.nature_multiple
      AND co.nb_logements = 1
      AND co.nb_commerces = 0
      AND v.valeur_fonciere IS NOT NULL
      AND l.surface_reelle_bati > 0
)
SELECT r.id_vente,
       r.date_mutation,
       extract(year FROM r.date_mutation)::int        AS annee,
       date_trunc('quarter', r.date_mutation)::date   AS trimestre,
       date_trunc('month', r.date_mutation)::date     AS mois,
       r.code_commune,
       c.code_departement,
       c.zone_idf,
       r.type_bien,
       r.surface,
       r.nb_pieces,
       r.nb_dependances,
       r.prix,
       round(r.prix_m2, 2) AS prix_m2,
       percent_rank() OVER (PARTITION BY c.code_departement, extract(year FROM r.date_mutation)
                            ORDER BY r.prix_m2) NOT BETWEEN 0.01 AND 0.99 AS aberrant
FROM retenue AS r
JOIN analytics.dim_commune AS c USING (code_commune);

COMMENT ON VIEW analytics.vente_logement IS 'Ventes d''un seul logement retenues pour le prix au m² ; « aberrant » signale les ventes hors des 1er et 99e centiles par département et par année';

COMMIT;
