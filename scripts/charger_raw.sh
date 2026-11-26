#!/usr/bin/env bash
# Charge un fichier DVF géolocalisé (.csv.gz) dans raw.dvf, tel quel.
#
# Usage : scripts/charger_raw.sh FICHIER LIVRAISON
#   FICHIER   : chemin du fichier .csv.gz (ex. data/raw/75.csv.gz)
#   LIVRAISON : livraison DVF d'origine au format AAAA-MM (ex. 2026-04)
#
# Le chargement est fait dans une seule transaction : en cas d'erreur, rien n'est chargé.
# Un même fichier (même empreinte SHA-256) ne peut pas être chargé deux fois.
# Les colonnes sont associées par leur nom, lu dans l'en-tête du fichier : l'ordre des
# colonnes peut donc varier d'une livraison à l'autre. Les noms lot_1_numero (nouvelles
# livraisons) et lot1_numero (anciennes) sont tous deux acceptés.

set -euo pipefail

if [ "$#" -ne 2 ]; then
    echo "Usage : $0 FICHIER LIVRAISON (ex. $0 data/raw/75.csv.gz 2026-04)" >&2
    exit 1
fi

FICHIER="$1"
LIVRAISON="$2"
BASE="${BASE:-french_property_prices}"

if [[ ! "$LIVRAISON" =~ ^[0-9]{4}-[0-9]{2}$ ]]; then
    echo "Livraison invalide : $LIVRAISON (format attendu AAAA-MM)" >&2
    exit 1
fi

# Colonnes attendues dans raw.dvf
ATTENDUES="id_mutation date_mutation numero_disposition nature_mutation valeur_fonciere adresse_numero adresse_suffixe adresse_nom_voie adresse_code_voie code_postal code_commune nom_commune code_departement ancien_code_commune ancien_nom_commune id_parcelle ancien_id_parcelle numero_volume lot1_numero lot1_surface_carrez lot2_numero lot2_surface_carrez lot3_numero lot3_surface_carrez lot4_numero lot4_surface_carrez lot5_numero lot5_surface_carrez nombre_lots code_type_local type_local surface_reelle_bati nombre_pieces_principales code_nature_culture nature_culture code_nature_culture_speciale nature_culture_speciale surface_terrain longitude latitude"

# En-tête du fichier, avec les noms lot_1_... ramenés à lot1_...
# (zcat est interrompu par head après la première ligne : on ignore ce signal)
ENTETE=$({ zcat "$FICHIER" 2>/dev/null || true; } | head -n 1 | tr -d '\r' | sed -E 's/lot_([1-5])_/lot\1_/g')
COLONNES=$(echo "$ENTETE" | tr ',' ' ')

# Chaque colonne du fichier doit être connue, et chaque colonne attendue doit être présente
for c in $COLONNES; do
    if [[ " $ATTENDUES " != *" $c "* ]]; then
        echo "Colonne inconnue dans le fichier : $c" >&2
        exit 1
    fi
done
for c in $ATTENDUES; do
    if [[ " $COLONNES " != *" $c "* ]]; then
        echo "Colonne absente du fichier : $c" >&2
        exit 1
    fi
done

NOM=$(basename "$FICHIER")
SHA=$(sha256sum "$FICHIER" | cut -d' ' -f1)
NB_LIGNES=$(( $(zcat "$FICHIER" | wc -l) - 1 ))   # sans la ligne d'en-tête

echo "Fichier   : $NOM"
echo "Livraison : $LIVRAISON"
echo "SHA-256   : $SHA"
echo "Lignes    : $NB_LIGNES"

psql -X -q -v ON_ERROR_STOP=1 -d "$BASE" <<SQL
BEGIN;

\copy raw.dvf ($ENTETE) FROM PROGRAM 'zcat "$FICHIER"' WITH (FORMAT csv, HEADER true)

INSERT INTO raw.chargement (fichier, livraison, sha256, nb_lignes_fichier, nb_lignes_chargees)
SELECT '$NOM', '$LIVRAISON', '$SHA', $NB_LIGNES, count(*)
FROM raw.dvf
WHERE id_chargement IS NULL
RETURNING id_chargement \gset

UPDATE raw.dvf SET id_chargement = :id_chargement WHERE id_chargement IS NULL;

COMMIT;
SQL

echo "Chargement terminé (id_chargement enregistré dans raw.chargement)."
