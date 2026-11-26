-- Tables du schéma raw : les fichiers DVF chargés tels quels.
-- Le script peut être relancé : il supprime puis recrée les tables (et vide donc raw).
-- Exécution : psql -d french_property_prices -f sql/schema/02_create_raw_tables.sql

BEGIN;

DROP TABLE IF EXISTS raw.dvf, raw.chargement CASCADE;

-- Journal des chargements : un fichier ne peut être chargé qu'une fois.
CREATE TABLE raw.chargement (
    id_chargement       integer GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    fichier             text NOT NULL,
    livraison           varchar(7) NOT NULL,
    sha256              char(64) NOT NULL UNIQUE,
    nb_lignes_fichier   integer NOT NULL,
    nb_lignes_chargees  integer NOT NULL,
    date_chargement     timestamptz NOT NULL DEFAULT now(),
    CHECK (nb_lignes_fichier = nb_lignes_chargees)
);
COMMENT ON TABLE raw.chargement IS 'Traçabilité : fichier, livraison DVF, empreinte SHA-256 et nombres de lignes';

-- Copie fidèle des fichiers DVF géolocalisés : toutes les colonnes en texte,
-- dans l'ordre du fichier, pour que l'import n'échoue jamais.
CREATE TABLE raw.dvf (
    id_mutation text,
    date_mutation text,
    numero_disposition text,
    nature_mutation text,
    valeur_fonciere text,
    adresse_numero text,
    adresse_suffixe text,
    adresse_nom_voie text,
    adresse_code_voie text,
    code_postal text,
    code_commune text,
    nom_commune text,
    code_departement text,
    ancien_code_commune text,
    ancien_nom_commune text,
    id_parcelle text,
    ancien_id_parcelle text,
    numero_volume text,
    lot1_numero text,
    lot1_surface_carrez text,
    lot2_numero text,
    lot2_surface_carrez text,
    lot3_numero text,
    lot3_surface_carrez text,
    lot4_numero text,
    lot4_surface_carrez text,
    lot5_numero text,
    lot5_surface_carrez text,
    nombre_lots text,
    code_type_local text,
    type_local text,
    surface_reelle_bati text,
    nombre_pieces_principales text,
    code_nature_culture text,
    nature_culture text,
    code_nature_culture_speciale text,
    nature_culture_speciale text,
    surface_terrain text,
    longitude text,
    latitude text,
    -- Colonnes ajoutées au chargement
    id_chargement integer REFERENCES raw.chargement ON DELETE CASCADE
);
COMMENT ON TABLE raw.dvf IS 'Lignes DVF brutes, sans transformation ; id_chargement renvoie au fichier d''origine';

COMMIT;
