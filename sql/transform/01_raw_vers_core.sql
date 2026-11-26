-- Remplissage du schéma core à partir de raw.dvf.
-- Rechargement complet : les tables de core sont vidées puis remplies à nouveau.
-- Exécution : psql -d french_property_prices -f sql/transform/01_raw_vers_core.sql
--
-- Règles appliquées (voir docs/modele_donnees.md) :
--   1. une vente = un id_mutation d'une livraison ;
--   2. les combinaisons locaux x natures de culture sont défaites, par vente,
--      disposition et parcelle : les terrains sont les natures de culture distinctes,
--      chaque local est répété (nombre de lignes / nombre de natures de culture) fois ;
--      si la division ne tombe pas juste, les lignes sont gardées telles quelles ;
--   3. une surface Carrez nulle ou négative est considérée comme absente ;
--   4. la nature d'une vente est la plus fréquente parmi ses lignes ; les ventes dont les
--      lignes portent plusieurs natures sont signalées (nature_multiple).

BEGIN;

-- Plus de mémoire pour les regroupements et les tris (valable pour cette transaction)
SET LOCAL work_mem = '512MB';

TRUNCATE core.lot, core.local, core.terrain, core.vente, core.parcelle, core.commune,
         core.departement, core.type_local, core.nature_mutation,
         core.nature_culture, core.nature_culture_speciale
RESTART IDENTITY CASCADE;

-- ---------------------------------------------------------------------------
-- 0. Lignes brutes avec leur livraison
-- ---------------------------------------------------------------------------
CREATE TEMP TABLE ligne ON COMMIT DROP AS
SELECT r.*,
       c.livraison,
       -- Clé texte d'une nature de culture (vide pour les lignes sans terrain)
       concat_ws('|', coalesce(r.code_nature_culture, ''),
                      coalesce(r.code_nature_culture_speciale, ''),
                      coalesce(r.surface_terrain, '')) AS cle_terrain
FROM raw.dvf AS r
JOIN raw.chargement AS c USING (id_chargement);

-- ---------------------------------------------------------------------------
-- 1. Tables de référence
-- ---------------------------------------------------------------------------
INSERT INTO core.departement (code_departement, zone_idf)
SELECT DISTINCT code_departement,
       CASE
           WHEN code_departement = '75' THEN 'Paris'
           WHEN code_departement IN ('92', '93', '94') THEN 'Petite couronne'
           WHEN code_departement IN ('77', '78', '91', '95') THEN 'Grande couronne'
       END
FROM ligne;

INSERT INTO core.commune (code_commune, nom_commune, code_departement)
SELECT code_commune, max(nom_commune), max(code_departement)
FROM ligne
GROUP BY code_commune;

INSERT INTO core.type_local (code_type_local, libelle)
SELECT DISTINCT code_type_local::smallint, type_local
FROM ligne
WHERE code_type_local IS NOT NULL;

INSERT INTO core.nature_mutation (libelle)
SELECT DISTINCT nature_mutation
FROM ligne
ORDER BY nature_mutation;

INSERT INTO core.nature_culture (code_nature_culture, libelle)
SELECT code_nature_culture, max(nature_culture)
FROM ligne
WHERE code_nature_culture IS NOT NULL
GROUP BY code_nature_culture;

INSERT INTO core.nature_culture_speciale (code_nature_culture_speciale, libelle)
SELECT code_nature_culture_speciale, max(nature_culture_speciale)
FROM ligne
WHERE code_nature_culture_speciale IS NOT NULL
GROUP BY code_nature_culture_speciale;

-- ---------------------------------------------------------------------------
-- 2. Parcelles et ventes
-- ---------------------------------------------------------------------------
INSERT INTO core.parcelle (id_parcelle, code_commune, longitude, latitude)
SELECT id_parcelle,
       max(code_commune),
       max(longitude)::numeric(9, 6),
       max(latitude)::numeric(9, 6)
FROM ligne
GROUP BY id_parcelle;

INSERT INTO core.vente (livraison, id_mutation, date_mutation, id_nature_mutation,
                        valeur_fonciere, nature_multiple)
SELECT v.livraison, v.id_mutation, v.date_mutation, n.id_nature_mutation,
       v.valeur_fonciere, v.nature_multiple
FROM (
    SELECT livraison,
           id_mutation,
           min(date_mutation)::date AS date_mutation,
           mode() WITHIN GROUP (ORDER BY nature_mutation) AS nature,
           max(valeur_fonciere)::numeric(15, 2) AS valeur_fonciere,
           count(DISTINCT nature_mutation) > 1 AS nature_multiple
    FROM ligne
    GROUP BY livraison, id_mutation
) AS v
JOIN core.nature_mutation AS n ON n.libelle = v.nature;

-- ---------------------------------------------------------------------------
-- 3. Locaux : on défait les combinaisons avec les natures de culture
-- ---------------------------------------------------------------------------
-- Lignes portant un local : un type de local, ou ni local ni terrain (bien non qualifié).
CREATE TEMP TABLE local_distinct ON COMMIT DROP AS
WITH candidat AS (
    SELECT * FROM ligne
    WHERE type_local IS NOT NULL OR code_nature_culture IS NULL
),
-- Nombre de natures de culture par vente, disposition et parcelle
groupe AS (
    SELECT livraison, id_mutation, numero_disposition, id_parcelle,
           count(DISTINCT cle_terrain) AS nb_terrains
    FROM candidat
    GROUP BY livraison, id_mutation, numero_disposition, id_parcelle
),
-- Locaux distincts et nombre de lignes de chacun
local_compte AS (
    SELECT livraison, id_mutation, numero_disposition, id_parcelle,
           code_type_local, surface_reelle_bati, nombre_pieces_principales, nombre_lots,
           numero_volume, adresse_numero, adresse_suffixe, adresse_nom_voie,
           adresse_code_voie, code_postal,
           lot1_numero, lot1_surface_carrez, lot2_numero, lot2_surface_carrez,
           lot3_numero, lot3_surface_carrez, lot4_numero, lot4_surface_carrez,
           lot5_numero, lot5_surface_carrez,
           count(*) AS nb_lignes
    FROM candidat
    GROUP BY livraison, id_mutation, numero_disposition, id_parcelle,
             code_type_local, surface_reelle_bati, nombre_pieces_principales, nombre_lots,
             numero_volume, adresse_numero, adresse_suffixe, adresse_nom_voie,
             adresse_code_voie, code_postal,
             lot1_numero, lot1_surface_carrez, lot2_numero, lot2_surface_carrez,
             lot3_numero, lot3_surface_carrez, lot4_numero, lot4_surface_carrez,
             lot5_numero, lot5_surface_carrez
)
SELECT lc.*,
       g.nb_terrains,
       -- La règle s'applique si tous les locaux du groupe ont un nombre de lignes
       -- multiple du nombre de natures de culture.
       bool_and(lc.nb_lignes % g.nb_terrains = 0)
           OVER (PARTITION BY lc.livraison, lc.id_mutation, lc.numero_disposition, lc.id_parcelle)
           AS groupe_coherent
FROM local_compte AS lc
JOIN groupe AS g USING (livraison, id_mutation, numero_disposition, id_parcelle);

-- Un local par occurrence réelle, avec un identifiant attribué ici
CREATE TEMP TABLE local_occurrence ON COMMIT DROP AS
SELECT row_number() OVER () AS id_local, d.*
FROM local_distinct AS d
CROSS JOIN LATERAL generate_series(
    1,
    CASE WHEN d.groupe_coherent THEN d.nb_lignes / d.nb_terrains ELSE d.nb_lignes END
) AS occurrence;

INSERT INTO core.local (
    id_local, id_vente, id_parcelle, numero_disposition, code_type_local,
    surface_reelle_bati, nombre_pieces_principales, nombre_lots, numero_volume,
    adresse_numero, adresse_suffixe, adresse_nom_voie, adresse_code_voie, code_postal)
OVERRIDING SYSTEM VALUE
SELECT o.id_local, v.id_vente, o.id_parcelle, o.numero_disposition,
       o.code_type_local::smallint,
       o.surface_reelle_bati::integer,
       o.nombre_pieces_principales::smallint,
       o.nombre_lots::smallint,
       o.numero_volume,
       o.adresse_numero, o.adresse_suffixe, o.adresse_nom_voie, o.adresse_code_voie,
       o.code_postal
FROM local_occurrence AS o
JOIN core.vente AS v USING (livraison, id_mutation);

-- Le compteur automatique repart après le dernier identifiant inséré
SELECT setval(pg_get_serial_sequence('core.local', 'id_local'),
              coalesce((SELECT max(id_local) FROM core.local), 1));

-- ---------------------------------------------------------------------------
-- 4. Lots : les colonnes lot1 à lot5 deviennent des lignes
-- ---------------------------------------------------------------------------
INSERT INTO core.lot (id_local, rang, numero_lot, surface_carrez)
SELECT o.id_local,
       lot.rang,
       lot.numero,
       CASE WHEN lot.surface::numeric > 0 THEN lot.surface::numeric(8, 2) END
FROM local_occurrence AS o
CROSS JOIN LATERAL (VALUES
    (1, o.lot1_numero, o.lot1_surface_carrez),
    (2, o.lot2_numero, o.lot2_surface_carrez),
    (3, o.lot3_numero, o.lot3_surface_carrez),
    (4, o.lot4_numero, o.lot4_surface_carrez),
    (5, o.lot5_numero, o.lot5_surface_carrez)
) AS lot (rang, numero, surface)
WHERE lot.numero IS NOT NULL;

-- ---------------------------------------------------------------------------
-- 5. Terrains : une ligne par nature de culture distincte
-- ---------------------------------------------------------------------------
INSERT INTO core.terrain (
    id_vente, id_parcelle, numero_disposition, code_nature_culture,
    code_nature_culture_speciale, surface_terrain)
SELECT DISTINCT v.id_vente, l.id_parcelle, l.numero_disposition, l.code_nature_culture,
       l.code_nature_culture_speciale, l.surface_terrain::integer
FROM ligne AS l
JOIN core.vente AS v USING (livraison, id_mutation)
WHERE l.code_nature_culture IS NOT NULL;

-- ---------------------------------------------------------------------------
-- 6. Bilan
-- ---------------------------------------------------------------------------
SELECT 'lignes brutes' AS element, count(*) AS nombre FROM ligne
UNION ALL SELECT 'ventes', count(*) FROM core.vente
UNION ALL SELECT 'locaux', count(*) FROM core.local
UNION ALL SELECT 'lots', count(*) FROM core.lot
UNION ALL SELECT 'terrains', count(*) FROM core.terrain
UNION ALL SELECT 'parcelles', count(*) FROM core.parcelle
UNION ALL SELECT 'communes', count(*) FROM core.commune
UNION ALL SELECT 'ventes à natures multiples', count(*) FROM core.vente WHERE nature_multiple
UNION ALL SELECT 'groupes non dédoublonnés', count(DISTINCT (livraison, id_mutation, numero_disposition, id_parcelle))
          FROM local_distinct WHERE NOT groupe_coherent;

COMMIT;

-- Statistiques à jour pour que PostgreSQL choisisse de bons plans de requête
ANALYZE core.vente, core.local, core.lot, core.terrain, core.parcelle, core.commune;
