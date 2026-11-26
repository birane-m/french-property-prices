-- Création des tables du schéma core (modèle décrit dans docs/modele_donnees.md).
-- Le script peut être relancé : il supprime puis recrée les tables.
-- Exécution : psql -d french_property_prices -f sql/schema/01_create_core_tables.sql

BEGIN;

DROP TABLE IF EXISTS
    core.lot, core.local, core.terrain, core.vente, core.parcelle, core.commune,
    core.departement, core.type_local, core.nature_mutation,
    core.nature_culture, core.nature_culture_speciale
CASCADE;

-- ---------------------------------------------------------------------------
-- Tables de référence
-- ---------------------------------------------------------------------------

CREATE TABLE core.departement (
    code_departement varchar(3) PRIMARY KEY,
    zone_idf         text CHECK (zone_idf IN ('Paris', 'Petite couronne', 'Grande couronne'))
);
COMMENT ON TABLE core.departement IS 'Départements présents dans les données, avec leur zone Île-de-France';
COMMENT ON COLUMN core.departement.zone_idf IS 'Paris (75), Petite couronne (92, 93, 94), Grande couronne (77, 78, 91, 95), vide ailleurs';

CREATE TABLE core.commune (
    code_commune     char(5) PRIMARY KEY,
    nom_commune      text NOT NULL,
    code_departement varchar(3) NOT NULL REFERENCES core.departement
);
COMMENT ON TABLE core.commune IS 'Communes (code INSEE actuel) ; à Paris, une commune par arrondissement';

CREATE TABLE core.type_local (
    code_type_local smallint PRIMARY KEY CHECK (code_type_local BETWEEN 1 AND 4),
    libelle         text NOT NULL UNIQUE
);
COMMENT ON TABLE core.type_local IS '1 maison, 2 appartement, 3 dépendance, 4 local industriel ou commercial';

CREATE TABLE core.nature_mutation (
    id_nature_mutation smallint GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    libelle            text NOT NULL UNIQUE
);
COMMENT ON TABLE core.nature_mutation IS 'Vente, VEFA, vente de terrain à bâtir, adjudication, expropriation, échange';

CREATE TABLE core.nature_culture (
    code_nature_culture varchar(2) PRIMARY KEY,
    libelle             text NOT NULL
);
COMMENT ON TABLE core.nature_culture IS 'Usage du terrain selon le cadastre (sols, jardins, terrains à bâtir...)';

CREATE TABLE core.nature_culture_speciale (
    code_nature_culture_speciale varchar(5) PRIMARY KEY,
    libelle                      text NOT NULL
);
COMMENT ON TABLE core.nature_culture_speciale IS 'Usage détaillé du terrain (jardin d''agrément, piscine...)';

-- ---------------------------------------------------------------------------
-- Tables principales
-- ---------------------------------------------------------------------------

CREATE TABLE core.parcelle (
    id_parcelle  char(14) PRIMARY KEY,
    code_commune char(5) NOT NULL REFERENCES core.commune,
    longitude    numeric(9, 6) CHECK (longitude BETWEEN -180 AND 180),
    latitude     numeric(9, 6) CHECK (latitude BETWEEN -90 AND 90)
);
COMMENT ON TABLE core.parcelle IS 'Parcelles cadastrales ; coordonnées du centre de la parcelle (WGS-84)';

CREATE TABLE core.vente (
    id_vente           bigint GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    livraison          varchar(7) NOT NULL,
    id_mutation        text NOT NULL,
    date_mutation      date NOT NULL,
    id_nature_mutation smallint NOT NULL REFERENCES core.nature_mutation,
    valeur_fonciere    numeric(15, 2) CHECK (valeur_fonciere >= 0),
    nature_multiple    boolean NOT NULL DEFAULT false,
    UNIQUE (livraison, id_mutation)
);
COMMENT ON TABLE core.vente IS 'Une ligne par vente (id_mutation d''une livraison DVF)';
COMMENT ON COLUMN core.vente.livraison IS 'Livraison DVF d''origine, au format AAAA-MM (id_mutation n''est pas stable entre livraisons)';
COMMENT ON COLUMN core.vente.valeur_fonciere IS 'Prix de la vente ; vide pour les ventes sans prix';
COMMENT ON COLUMN core.vente.id_nature_mutation IS 'Nature la plus fréquente parmi les lignes de la vente';
COMMENT ON COLUMN core.vente.nature_multiple IS 'Vrai si les lignes de la vente portent plusieurs natures (ex. Vente et VEFA) ; à exclure des indicateurs de prix';

CREATE TABLE core.local (
    id_local                  bigint GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    id_vente                  bigint NOT NULL REFERENCES core.vente ON DELETE CASCADE,
    id_parcelle               char(14) NOT NULL REFERENCES core.parcelle,
    numero_disposition        varchar(6),
    code_type_local           smallint REFERENCES core.type_local,
    surface_reelle_bati       integer CHECK (surface_reelle_bati >= 0),
    nombre_pieces_principales smallint CHECK (nombre_pieces_principales >= 0),
    nombre_lots               smallint CHECK (nombre_lots >= 0),
    numero_volume             text,
    adresse_numero            text,
    adresse_suffixe           varchar(1),
    adresse_nom_voie          text,
    adresse_code_voie         varchar(4),
    code_postal               char(5)
);
COMMENT ON TABLE core.local IS 'Une ligne par local vendu, après suppression des combinaisons avec les natures de culture';
COMMENT ON COLUMN core.local.code_type_local IS 'Vide pour les lignes DVF sans local qualifié';

CREATE TABLE core.lot (
    id_local       bigint NOT NULL REFERENCES core.local ON DELETE CASCADE,
    rang           smallint NOT NULL CHECK (rang BETWEEN 1 AND 5),
    numero_lot     text NOT NULL,
    surface_carrez numeric(8, 2) CHECK (surface_carrez > 0),
    PRIMARY KEY (id_local, rang)
);
COMMENT ON TABLE core.lot IS 'Lots de copropriété rattachés au local de leur ligne DVF (5 au maximum)';

CREATE TABLE core.terrain (
    id_terrain                   bigint GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    id_vente                     bigint NOT NULL REFERENCES core.vente ON DELETE CASCADE,
    id_parcelle                  char(14) NOT NULL REFERENCES core.parcelle,
    numero_disposition           varchar(6),
    code_nature_culture          varchar(2) NOT NULL REFERENCES core.nature_culture,
    code_nature_culture_speciale varchar(5) REFERENCES core.nature_culture_speciale,
    surface_terrain              integer CHECK (surface_terrain >= 0)
);
COMMENT ON TABLE core.terrain IS 'Une ligne par nature de culture vendue, pour une vente et une parcelle';

COMMIT;
