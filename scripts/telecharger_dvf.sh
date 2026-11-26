#!/usr/bin/env bash
# Télécharge les fichiers annuels DVF géolocalisés (Etalab) dans data/raw/.
#
# Usage : scripts/telecharger_dvf.sh
#
# Livraison d'octobre 2026 : juillet 2021 à juin 2026.
# Les identifiants ci-dessous sont ceux des ressources de la page
# https://www.data.gouv.fr/datasets/demandes-de-valeurs-foncieres-geolocalisees
# Ils peuvent changer à la livraison suivante : les vérifier sur la page avant de relancer.

set -euo pipefail

DOSSIER="data/raw"
mkdir -p "$DOSSIER"

# nom_du_fichier  identifiant_de_ressource
FICHIERS="
dvf_2021_s2.csv.gz 57ec266f-be5f-4daf-a9ce-b3af60391708
dvf_2022.csv.gz    8e32f824-9382-40b3-b0f5-3997aa4c4351
dvf_2023.csv.gz    c7cc1608-2e27-4754-8f59-54391ef363c6
dvf_2024.csv.gz    e7421d40-c719-459c-a942-38d3a0a23fdf
dvf_2025.csv.gz    b3a0c6d2-2a5a-45a3-81a8-9e860caf5e14
dvf_2026_s1.csv.gz 4fa87df4-ac08-447f-8460-2daed16c2cfb
"

echo "$FICHIERS" | while read -r NOM ID; do
    [ -z "$NOM" ] && continue
    if [ -f "$DOSSIER/$NOM" ]; then
        echo "Déjà présent : $NOM"
        continue
    fi
    echo "Téléchargement : $NOM"
    wget -q --show-progress -O "$DOSSIER/$NOM.part" "https://www.data.gouv.fr/fr/datasets/r/$ID"
    mv "$DOSSIER/$NOM.part" "$DOSSIER/$NOM"
done

echo "Fichiers disponibles :"
ls -lh "$DOSSIER"/dvf_*.csv.gz
