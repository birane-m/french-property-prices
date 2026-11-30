#!/usr/bin/env bash
# Reconstruit entièrement la base french_property_prices à partir des fichiers DVF
# présents dans data/raw/ (téléchargés avec scripts/telecharger_dvf.sh).
#
# Usage : scripts/reconstruire_base.sh [LIVRAISON]
#   LIVRAISON : livraison DVF des fichiers, au format AAAA-MM (par défaut 2026-10)
#
# La base doit exister (createdb french_property_prices).
# Attention : le script vide et recharge les schémas raw, core et analytics.
# Durée indicative sur un ordinateur portable : environ 30 minutes pour la France entière.

set -euo pipefail

LIVRAISON="${1:-2026-10}"
BASE="${BASE:-french_property_prices}"
export BASE

# Le script s'exécute depuis la racine du dépôt, quel que soit le dossier d'appel
cd "$(dirname "$0")/.."

executer() {
    echo
    echo "=== $1"
    psql -X -q -P pager=off -v ON_ERROR_STOP=1 -d "$BASE" -f "$1"
}

FICHIERS=(data/raw/dvf_*.csv.gz)
if [ ! -e "${FICHIERS[0]}" ]; then
    echo "Aucun fichier data/raw/dvf_*.csv.gz : lancer d'abord scripts/telecharger_dvf.sh" >&2
    exit 1
fi

debut=$(date +%s)

# 1. Schémas et tables
executer sql/schema/00_create_schemas.sql
executer sql/schema/01_create_core_tables.sql
executer sql/schema/02_create_raw_tables.sql

# 2. Chargement des fichiers bruts
for fichier in "${FICHIERS[@]}"; do
    echo
    echo "=== Chargement de $fichier"
    scripts/charger_raw.sh "$fichier" "$LIVRAISON"
done

# 3. Transformation, index et contrôles
executer sql/transform/01_raw_vers_core.sql
executer sql/schema/03_create_core_indexes.sql
executer sql/checks/01_controles_chargement.sql

# 4. Couche d'analyse
executer sql/analytics/01_vues_analytics.sql
executer sql/analytics/02_vue_materialisee.sql

fin=$(date +%s)
echo
echo "Base reconstruite en $(( (fin - debut) / 60 )) min. Vérifier que tous les contrôles sont OK."
