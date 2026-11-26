# Modèle de données

Ce document décrit la structure de la base `french_property_prices` : les tables du
schéma `core`, leurs clés, leurs relations et les choix de modélisation.
La signification des colonnes d'origine est décrite dans
[`dictionnaire_donnees.md`](dictionnaire_donnees.md).

## 1. Principe

Le fichier DVF mélange plusieurs informations sur chaque ligne : la vente, le local,
les lots, le terrain, la parcelle et la commune. Le prix est répété sur toutes les
lignes d'une vente, et les combinaisons locaux × natures de culture multiplient les lignes.

Le modèle range chaque information à **un seul endroit** (normalisation) :

- une information qui ne dépend que de la vente (date, prix) va dans `vente` ;
- une information qui ne dépend que de la parcelle (commune, coordonnées) va dans `parcelle` ;
- une information qui ne dépend que du local (type, surface, pièces) va dans `local` ;
- et ainsi de suite.

La base est organisée en trois schémas :

| Schéma | Rôle |
|---|---|
| `raw` | Fichiers DVF chargés tels quels, toutes colonnes en texte |
| `core` | Tables propres et normalisées (ce document) |
| `analytics` | Vues d'indicateurs, organisées en étoile pour les analyses et Power BI |

## 2. Diagramme

```mermaid
erDiagram
    DEPARTEMENT ||--o{ COMMUNE : contient
    COMMUNE ||--o{ PARCELLE : contient
    NATURE_MUTATION ||--o{ VENTE : qualifie
    VENTE ||--o{ LOCAL : comprend
    VENTE ||--o{ TERRAIN : comprend
    PARCELLE ||--o{ LOCAL : porte
    PARCELLE ||--o{ TERRAIN : porte
    TYPE_LOCAL |o--o{ LOCAL : qualifie
    LOCAL ||--o{ LOT : "comprend (0 à 5)"
    NATURE_CULTURE ||--o{ TERRAIN : qualifie
    NATURE_CULTURE_SPECIALE |o--o{ TERRAIN : precise

    DEPARTEMENT {
        varchar code_departement PK
        text zone_idf
    }
    COMMUNE {
        char code_commune PK
        text nom_commune
        varchar code_departement FK
    }
    PARCELLE {
        char id_parcelle PK
        char code_commune FK
        numeric longitude
        numeric latitude
    }
    VENTE {
        bigint id_vente PK
        varchar livraison
        text id_mutation
        date date_mutation
        smallint id_nature_mutation FK
        numeric valeur_fonciere
    }
    LOCAL {
        bigint id_local PK
        bigint id_vente FK
        char id_parcelle FK
        varchar numero_disposition
        smallint code_type_local FK
        integer surface_reelle_bati
        smallint nombre_pieces_principales
        smallint nombre_lots
        text numero_volume
        text adresse
    }
    LOT {
        bigint id_local PK, FK
        smallint rang PK
        text numero_lot
        numeric surface_carrez
    }
    TERRAIN {
        bigint id_terrain PK
        bigint id_vente FK
        char id_parcelle FK
        varchar numero_disposition
        varchar code_nature_culture FK
        varchar code_nature_culture_speciale FK
        integer surface_terrain
    }
    TYPE_LOCAL {
        smallint code_type_local PK
        text libelle
    }
    NATURE_MUTATION {
        smallint id_nature_mutation PK
        text libelle
    }
    NATURE_CULTURE {
        varchar code_nature_culture PK
        text libelle
    }
    NATURE_CULTURE_SPECIALE {
        varchar code_nature_culture_speciale PK
        text libelle
    }
```

Dans `LOCAL`, « adresse » regroupe les colonnes `adresse_numero`, `adresse_suffixe`,
`adresse_nom_voie`, `adresse_code_voie` et `code_postal`.

## 3. Les tables

### Tables principales

| Table | Une ligne = | Clé primaire | Contenu |
|---|---|---|---|
| `vente` | une vente (un `id_mutation` d'une livraison) | `id_vente` (numéro automatique) | date, nature, prix |
| `local` | un local vendu | `id_local` (numéro automatique) | type, surface, pièces, nombre de lots, adresse |
| `lot` | un lot d'un local | (`id_local`, `rang`) | numéro du lot, surface Carrez |
| `terrain` | une nature de culture vendue | `id_terrain` (numéro automatique) | nature de culture, surface du terrain |
| `parcelle` | une parcelle cadastrale | `id_parcelle` (14 caractères) | commune, longitude, latitude |

### Tables de référence

| Table | Clé primaire | Contenu |
|---|---|---|
| `departement` | `code_departement` | zone Île-de-France : Paris (75), petite couronne (92, 93, 94), grande couronne (77, 78, 91, 95), vide ailleurs |
| `commune` | `code_commune` | nom de la commune, département |
| `type_local` | `code_type_local` | 1 maison, 2 appartement, 3 dépendance, 4 local industriel ou commercial |
| `nature_mutation` | `id_nature_mutation` | vente, VEFA, vente de terrain à bâtir, adjudication, expropriation, échange |
| `nature_culture` | `code_nature_culture` | sols, jardins, terrains à bâtir, prés... |
| `nature_culture_speciale` | `code_nature_culture_speciale` | jardin d'agrément, piscine, vignes AOC... |

## 4. Relations et cardinalités

| Relation | Cardinalité | Lecture |
|---|---|---|
| `departement` → `commune` | 1 à n | un département contient plusieurs communes |
| `commune` → `parcelle` | 1 à n | une commune contient plusieurs parcelles |
| `nature_mutation` → `vente` | 1 à n | chaque vente a une nature |
| `vente` → `local` | 1 à n (0 possible) | une vente comprend des locaux ; une vente de terrain seul n'en a pas |
| `vente` → `terrain` | 1 à n (0 possible) | une vente peut comprendre des natures de culture |
| `parcelle` → `local`, `terrain` | 1 à n | un local ou un terrain est situé sur une parcelle |
| `type_local` → `local` | 0 ou 1 à n | le type peut manquer (lignes sans local qualifié) |
| `local` → `lot` | 1 à 0..5 | DVF ne détaille que les 5 premiers lots |
| `nature_culture` → `terrain` | 1 à n | chaque terrain a une nature de culture |

Une vente et une parcelle sont liées **plusieurs à plusieurs** à travers `local` et
`terrain` : une vente peut porter sur plusieurs parcelles, et une parcelle peut être
concernée par plusieurs ventes.

## 5. Choix de modélisation

### La commune est rattachée à la parcelle, pas à la vente
Dans l'échantillon de Paris 2024, 51 ventes portent sur plusieurs arrondissements.
La commune dépend donc de la parcelle. Les coordonnées aussi : chaque parcelle a une
seule position.

### Une clé propre aux ventes
`id_mutation` n'est pas stable d'une livraison à l'autre. La table `vente` a son propre
identifiant (`id_vente`, numéro automatique). `id_mutation` et la livraison d'origine
(par exemple `2026-10`) sont conservés pour la traçabilité, avec une contrainte d'unicité
sur le couple (`livraison`, `id_mutation`).

### Les combinaisons locaux × natures de culture sont défaites au chargement
Pour une vente et une parcelle, les lignes DVF sont le produit des locaux et des natures
de culture. Au chargement :

- les **terrains** sont les natures de culture distinctes ;
- les **locaux** sont les locaux distincts, chacun répété autant de fois qu'il apparaît
  réellement : nombre de lignes du local ÷ nombre de natures de culture.

Cette règle vaut pour 99,98 % des couples (vente, parcelle) de l'échantillon
(36 703 sur 36 709). Les autres sont chargés sans dédoublonnage, et leur nombre est
contrôlé. Grâce à ce traitement, un appartement n'est plus compté plusieurs fois
dans le calcul du prix au m².

### Les lots sont rattachés au local de leur ligne
DVF ne donne pas la correspondance entre lots et locaux : les lots d'une ligne sont
rattachés au local de cette ligne, sans garantie que ce soit le bon. Seuls les cinq
premiers lots existent ; `nombre_lots` donne le total.

### Les codes et leurs libellés sont séparés
`code_type_local` et `type_local` disent la même chose : seul le code est conservé dans
`local`, le libellé est dans la table de référence. Même principe pour les natures de
culture et les natures de mutation.

### Écarts volontaires à la normalisation
- **L'adresse reste dans `local`.** Une table d'adresses serait plus rigoureuse, mais les
  adresses ne sont pas analysées. Les quelques lignes de terrain sans local perdent
  leur adresse.
- **`numero_disposition` est stocké sur `local` et `terrain`.** Une vente peut regrouper
  plusieurs dispositions (129 ventes à Paris en 2024).

### Index
Les clés primaires sont indexées automatiquement. Les index sur les clés étrangères et
les colonnes de filtre ne sont pas créés ici : ils font l'objet de l'étude d'optimisation,
qui mesure leur effet avant et après.

## 6. Limites connues

- **Pas d'identité réelle des locaux** : deux caves identiques d'une même vente donnent
  deux lignes indiscernables dans `local`.
- **Correspondance lots-locaux approximative**, héritée de DVF.
- **Identifiant de vente non durable** : `id_vente` est recréé à chaque rechargement.
  Une nouvelle livraison DVF implique un rechargement complet (point ouvert P4).
- **Plus de jointures** pour les analyses : elles sont regroupées dans les vues du schéma
  `analytics`.

## 7. Couche d'analyse (schéma `analytics`)

Les vues de `analytics` présenteront les données sous la forme d'un **schéma en étoile** :
une table centrale des ventes de logements (prix, surface, prix au m²) entourée de
dimensions descriptives (date, commune, département, type de bien). Elles seront
conçues pendant la phase d'analyse.
