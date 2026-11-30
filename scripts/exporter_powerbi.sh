#!/usr/bin/env bash
# Exporte les données du tableau de bord Power BI en fichiers CSV.
#
# Usage : scripts/exporter_powerbi.sh DOSSIER
#   DOSSIER : dossier de destination, par exemple un dossier de la partition Windows
#             (/media/birane/Windows/Users/.../french-property-prices)
#
# Fichiers produits (séparateur virgule, décimales avec un point, encodage UTF-8) :
#   ventes_logement.csv : ventes de la vue matérialisée, valeurs aberrantes exclues
#   communes.csv        : dimension géographique (commune, département, zone Île-de-France)
# Ces fichiers contiennent des données agrégées par vente, sans adresse : ils ne doivent
# pas pour autant être publiés (ils restent hors du dépôt).

set -euo pipefail

if [ "$#" -ne 1 ]; then
    echo "Usage : $0 DOSSIER" >&2
    exit 1
fi

DOSSIER="$1"
BASE="${BASE:-french_property_prices}"
mkdir -p "$DOSSIER"

psql -X -q -v ON_ERROR_STOP=1 -d "$BASE" <<SQL
\copy (SELECT id_vente, date_mutation, annee, trimestre, mois, code_commune, code_departement, zone_idf, type_bien, surface, nb_pieces, nb_dependances, prix, prix_m2 FROM analytics.vente_logement_mv WHERE NOT aberrant ORDER BY date_mutation) TO '$DOSSIER/ventes_logement.csv' WITH (FORMAT csv, HEADER true, ENCODING 'UTF8')
\copy (SELECT code_commune, nom_commune, code_departement, zone_idf FROM analytics.dim_commune ORDER BY code_commune) TO '$DOSSIER/communes.csv' WITH (FORMAT csv, HEADER true, ENCODING 'UTF8')
SQL

echo "Fichiers exportés dans $DOSSIER :"
ls -lh "$DOSSIER"/ventes_logement.csv "$DOSSIER"/communes.csv
echo "Lignes (en-tête compris) :"
wc -l "$DOSSIER"/ventes_logement.csv "$DOSSIER"/communes.csv
