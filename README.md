# French Property Prices

Analyse des prix de l'immobilier résidentiel en France à partir des **7,3 millions de ventes**
publiées par l'État (données DVF, juillet 2021 à juin 2026), avec un zoom sur Paris et
l'Île-de-France.

Le projet couvre toute la chaîne : chargement et modélisation des données dans
**PostgreSQL**, transformations en **SQL**, étude d'**optimisation** des requêtes,
analyses en **Python** et tableau de bord **Power BI**.

![Tableau de bord Power BI, page France](reports/powerbi/powerbi_france.png)

## Questions étudiées

1. Quel est le prix médian au m² selon le territoire et le type de bien ?
2. Comment les prix et le nombre de ventes ont-ils évolué depuis 2021 ?
3. Quels territoires ont le plus baissé ou augmenté ?
4. Comment se situent Paris, la petite couronne et la grande couronne ?
5. Le prix au m² dépend-il de la surface et du nombre de pièces ?

## Principaux résultats

- **Le nombre de ventes a chuté, pas les prix au niveau national.** Entre 2022 et début 2024,
  les ventes trimestrielles ont baissé de 43 % pour les appartements et de 48 % pour les
  maisons. Sur la même période, le prix médian national est resté stable (environ
  3 200 à 3 400 €/m² pour les appartements, 2 050 à 2 280 €/m² pour les maisons).
- **L'Île-de-France a baissé, Paris en tête.** De 2022 à 2024, le prix médian des appartements
  a reculé de 11 % à Paris (10 685 à 9 536 €/m²), de 10 % en petite couronne et de 6 % en
  grande couronne. Il remonte légèrement en 2025.
- **Des écarts importants dans Paris** : en 2025, de 8 000 €/m² dans le 19e à 13 824 €/m²
  dans le 6e.
- **Les petites surfaces sont les plus chères au m²**, en France comme à Paris.
- **Les résultats sont validés** par les statistiques officielles DVF : corrélation de
  0,999 entre nos médianes départementales et les médianes publiées, écart médian de
  −0,8 %, et la même médiane pour Paris (10 116 €/m²).

![Évolution des prix en Île-de-France, base 100 en 2022](reports/figures/03_ile_de_france_base100.png)

## Architecture

```mermaid
flowchart LR
    A[Fichiers DVF<br>data.gouv.fr] -->|charger_raw.sh| B[(raw<br>données brutes)]
    B -->|01_raw_vers_core.sql| C[(core<br>modèle normalisé)]
    C -->|vues analytics| D[(analytics<br>vue matérialisée)]
    D --> E[Requêtes SQL]
    D --> F[Notebooks Python]
    D -->|export CSV| G[Power BI]
```

La base suit une logique ELT en trois schémas :

| Schéma | Rôle |
|---|---|
| `raw` | Les fichiers chargés tels quels (tout en texte), avec un journal des chargements (empreinte, nombre de lignes). |
| `core` | Un modèle normalisé de 11 tables : ventes, locaux, lots, terrains, parcelles, communes, départements et tables de référence. Clés, contraintes et commentaires. |
| `analytics` | Les ventes de logements prêtes pour l'analyse (prix au m², valeurs aberrantes repérées), stockées dans une vue matérialisée indexée. |

Le passage de `raw` à `core` corrige les pièges du format DVF : une vente est répartie sur
plusieurs lignes, son prix est répété sur chaque ligne, et les combinaisons locaux ×
terrains multiplient les lignes. Le détail est dans le [modèle de données](docs/modele_donnees.md).

### Règles de calcul

- **Unité** : la vente (une mutation).
- **Prix au m²** : ventes simples d'**un seul logement** (appartement ou maison), sans local
  commercial, avec un prix et une surface bâtie connus. Prix au m² = prix de vente / surface
  du logement.
- **Valeurs aberrantes** : en dehors des 1er et 99e centiles du prix au m², par département
  et par année. Elles sont exclues des indicateurs.
- **Seuil de publication** : un indicateur n'est affiché que s'il repose sur au moins
  30 ventes.

## Optimisation

Les analyses lisaient d'abord une vue qui recalculait tout à chaque requête. L'étude compare
plusieurs optimisations, mesurées avec `EXPLAIN (ANALYZE, BUFFERS)` sur les données complètes :

| Expérience | Requête sélective (Paris, 2025) | Requête large (France, par trimestre) |
|---|---|---|
| Vue de référence | 113,8 s | 154,8 s |
| Index sur les clés étrangères | 111,1 s (aucun gain) | 155,0 s |
| Vue matérialisée | 0,47 s | 2,5 s |
| Vue matérialisée + index (département, année) | **0,022 s** | |

La requête sélective devient environ **5 000 fois plus rapide**. Le partitionnement par année
a aussi été testé (temps divisé par 2,4) mais n'a pas été retenu. L'analyse des plans
d'exécution et les choix sont détaillés dans l'[étude d'optimisation](docs/optimisation.md).

## Tableau de bord

Deux pages : la France (prix, volumes, départements, filtres par année et type de bien) et
l'Île-de-France (zones et arrondissements de Paris).

![Tableau de bord Power BI, page Île-de-France](reports/powerbi/powerbi_ile_de_france.png)

Le tableau de bord complet est disponible en [PDF](reports/powerbi/dashboard_powerbi.pdf).
Le fichier `.pbix` n'est pas versionné, car il contient toutes les ventes.

## Technologies

PostgreSQL 16, SQL (fenêtrage, CTE, `LATERAL`, vues matérialisées, index), Bash, Python
(pandas, SQLAlchemy, matplotlib, JupyterLab), Power BI (Power Query, DAX), LaTeX.

## Structure du dépôt

```
├── docs/
│   ├── cahier_des_charges/      # Cahier des charges (LaTeX) et sa version PDF
│   ├── dictionnaire_donnees.md  # Signification des colonnes DVF
│   ├── modele_donnees.md        # Modèle de la base et choix de conception
│   └── optimisation.md          # Étude d'optimisation
├── notebooks/
│   ├── 01_exploration.ipynb     # Exploration d'un échantillon (Paris, 2024)
│   └── 02_analyses.ipynb        # Analyses nationales et validation
├── reports/
│   ├── figures/                 # Graphiques des notebooks
│   ├── optimisation/            # Plans d'exécution mesurés
│   ├── powerbi/                 # Export du tableau de bord
│   └── resultats/               # Résultats des requêtes SQL
├── scripts/                     # Téléchargement, chargement, reconstruction, export
├── sql/
│   ├── schema/                  # Schémas, tables et index
│   ├── transform/               # Passage de raw à core
│   ├── checks/                  # Contrôles de qualité du chargement
│   ├── analytics/               # Vues d'analyse et vue matérialisée
│   ├── queries/                 # Requêtes répondant aux questions
│   └── optimization/            # Scripts de l'étude d'optimisation
└── src/db.py                    # Connexion à la base depuis Python
```

## Reproduire le projet

Prérequis : PostgreSQL 16, Python 3.12, `wget`, et environ 15 Go d'espace disque
(la base complète occupe 12 Go). Les données ne sont pas dans le dépôt : elles sont
téléchargées depuis data.gouv.fr.

```bash
git clone git@github.com:birane-m/french-property-prices.git
cd french-property-prices

# Environnement Python
python3 -m venv .venv
source .venv/bin/activate
pip install -r requirements.txt
nbstripout --install --attributes .gitattributes

# Base de données (environ 30 minutes pour la France entière)
createdb french_property_prices
scripts/telecharger_dvf.sh
scripts/reconstruire_base.sh 2026-10
```

Le script de reconstruction crée les schémas, charge les fichiers, construit le modèle,
lance les contrôles de qualité (tous doivent être `OK`) et crée la couche d'analyse.

Ensuite :

```bash
# Requêtes d'analyse
psql -d french_property_prices -f sql/queries/q1_prix_median.sql

# Notebooks
jupyter lab

# Export des données pour Power BI
scripts/exporter_powerbi.sh data/export
```

La validation du notebook 2 utilise aussi le fichier des statistiques DVF publié sur
data.gouv.fr, à placer dans `data/raw/stats_dvf_totales.csv`.

## Données et limites

- Source : [Demandes de valeurs foncières géolocalisées](https://www.data.gouv.fr/datasets/demandes-de-valeurs-foncieres-geolocalisees)
  (DGFiP, Etalab), Licence Ouverte. Livraison d'octobre 2026, ventes de juillet 2021 à
  juin 2026.
- L'Alsace-Moselle (67, 68, 57) et Mayotte ne sont pas couvertes par DVF.
- Les années 2021 et 2026 sont incomplètes : les comparaisons annuelles portent sur 2022 à 2025.
- DVF ne contient ni l'état du bien, ni l'étage, ni la présence d'un ascenseur : le prix au m²
  reste une mesure brute.
- Les données détaillées ne sont jamais publiées dans ce dépôt : seuls des résultats agrégés
  le sont.

## Documentation

- [Cahier des charges](docs/cahier_des_charges.pdf)
- [Dictionnaire des données](docs/dictionnaire_donnees.md)
- [Modèle de données](docs/modele_donnees.md)
- [Étude d'optimisation](docs/optimisation.md)

## Auteur

Papa Birane Mbengue, élève ingénieur en informatique à Sup Galilée.
