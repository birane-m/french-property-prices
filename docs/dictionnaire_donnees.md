# Dictionnaire des données DVF

Ce document explique ce que contiennent les données utilisées par le projet : le vocabulaire
de l'immobilier, la logique des lignes du fichier et la signification de chaque colonne.

Sources : notice descriptive des fichiers DVF (DGFiP) et page des DVF géolocalisées
(Etalab), sur data.gouv.fr.

Exemple utilisé dans tout le document :

> Marie vend à Paul son appartement parisien, avec une cave et une place de parking,
> pour 500 000 €.

---

## 1. Vocabulaire

### Les acteurs et les documents

| Terme | Définition simple |
|---|---|
| Notaire | Professionnel obligatoire pour toute vente immobilière. Il vérifie que tout est en règle et rédige le contrat de vente. |
| Acte (acte notarié) | Le contrat de vente signé chez le notaire. Il prouve que Paul est devenu propriétaire. |
| Publicité foncière | Service de l'État qui enregistre tous les actes dans un registre officiel. Les données DVF viennent de ce registre. |
| Cadastre | Carte officielle de la France découpée en terrains, tenue par l'administration fiscale pour calculer les impôts locaux. |

### La vente

| Terme | Définition simple |
|---|---|
| Mutation | Changement de propriétaire. La vente de Marie à Paul est une mutation. |
| À titre onéreux | En échange d'une contrepartie, en général de l'argent. Les donations et héritages n'en sont pas : ils ne figurent pas dans DVF. |
| Disposition | Une opération juridique à l'intérieur d'un acte. DVF ne garde que les ventes, chacune avec un seul prix. En pratique, une disposition est une vente. |
| Valeur foncière | Le prix de vente (les 500 000 €). |
| Frais de notaire | Taxes payées par l'acheteur en plus du prix. Non inclus dans la valeur foncière. |

### Les natures de mutation

| Valeur | Signification |
|---|---|
| Vente | Le cas classique. |
| Vente en l'état futur d'achèvement (VEFA) | Achat « sur plan » d'un logement pas encore construit. |
| Vente terrain à bâtir | Terrain vendu pour y construire. |
| Adjudication | Vente aux enchères, souvent après une saisie. |
| Expropriation | L'État oblige un propriétaire à vendre (par exemple pour une route). |
| Échange | Deux propriétaires s'échangent leurs biens. |

### Les biens

| Terme | Définition simple |
|---|---|
| Copropriété | Immeuble partagé entre plusieurs propriétaires. Chacun possède son logement, tous possèdent ensemble le hall, l'escalier, la toiture. |
| Parties communes | Les espaces partagés d'une copropriété (hall, escalier, ascenseur). |
| Lot | Morceau d'immeuble qu'on peut posséder et vendre séparément. Marie vend trois lots : l'appartement, la cave et le parking. |
| Local | Découpage des biens utilisé par les impôts. Un local peut regrouper plusieurs lots ; DVF ne dit pas lesquels. |
| Dépendance | Pièce annexe qui n'est pas un logement : cave, garage, parking, cellier, abri de jardin. |
| Local industriel ou commercial | Boutique, bureau, entrepôt, atelier. |

### Les surfaces

| Terme | Définition simple |
|---|---|
| Surface Carrez | Surface réellement habitable d'un lot de copropriété, indiquée dans l'acte. Exclut les murs, les parties de moins de 1,80 m de hauteur et les espaces de moins de 8 m². Souvent absente du fichier. |
| Surface réelle bâtie | Surface mesurée par les impôts, au sol entre les murs, arrondie au m² inférieur. Les dépendances n'en ont pas. Mieux renseignée que la surface Carrez. |
| Pièces principales | Pièces où l'on vit (séjour, chambres). Cuisine, salle de bains et toilettes ne comptent pas. Un « T3 » a 3 pièces principales. |

### Les terrains

| Terme | Définition simple |
|---|---|
| Parcelle | Morceau de terrain du cadastre, avec un propriétaire. Un immeuble est construit sur une parcelle. |
| Section | Quartier du cadastre, qui regroupe plusieurs parcelles. |
| Nature de culture | Usage du terrain selon le cadastre : sol (sous un bâtiment), jardin, terrain à bâtir, prés, vignes, bois... |
| Volume | Découpage en hauteur plutôt qu'au sol, pour les constructions complexes (tour avec bureaux, commerces et parking appartenant à des propriétaires différents). Rare. |

---

## 2. La logique des lignes

Le fichier ne contient pas une ligne par vente, mais **une ligne par local** (ou par nature
de culture).

- Un **acte** contient une ou plusieurs **dispositions** (ventes).
- Chaque disposition a **un seul prix**, regroupé sous `id_mutation`.
- Chaque disposition occupe **une ou plusieurs lignes** : une par local ou nature de culture.
- Le prix est **recopié** sur chaque ligne de la vente.

Pour la vente de Marie : une ligne pour l'appartement, une ligne par dépendance, et
500 000 € écrit sur chacune.

### Le piège des combinaisons

Quand une vente porte sur *n* locaux construits sur un terrain à *p* natures de culture,
le fichier contient toutes les combinaisons, soit **n × p lignes**.

Exemple : une maison et un garage (2 locaux) sur un terrain « sol + jardin »
(2 natures de culture) donnent 4 lignes : maison-sol, maison-jardin, garage-sol,
garage-jardin.

### Règles qui en découlent

1. Un nombre de ventes se compte avec `id_mutation`, jamais avec le nombre de lignes.
2. Le prix se lit une seule fois par vente ; il ne s'additionne pas sur les lignes.
3. Les surfaces non plus : additionner les lignes peut compter plusieurs fois la même
   surface bâtie ou le même terrain.

---

## 3. Les colonnes

### La vente

| Colonne | Signification | Exemple | Remarque |
|---|---|---|---|
| `id_mutation` | Identifiant de la vente, ajouté par Etalab pour regrouper les lignes | `2024-1193218` | **Non stable** d'une livraison à l'autre : ne pas l'utiliser comme clé durable |
| `date_mutation` | Date de signature de l'acte | `2024-01-04` | Format AAAA-MM-JJ |
| `numero_disposition` | Numéro de l'opération dans l'acte | `000001` | À lire en texte (zéros en tête) |
| `nature_mutation` | Type d'opération | `Vente` | Six valeurs possibles (voir section 1) |
| `valeur_fonciere` | Prix de vente déclaré | `1042000` | Inclut la TVA et les frais d'agence payés par le vendeur ; exclut les frais de notaire, les frais d'agence payés par l'acheteur et les meubles |

### L'adresse et la commune

| Colonne | Signification | Exemple | Remarque |
|---|---|---|---|
| `adresse_numero` | Numéro dans la rue | `4` | |
| `adresse_suffixe` | Complément du numéro (bis, ter, quater) | `B` | B, T ou Q |
| `adresse_nom_voie` | Nom de la rue | `VLA PERREUR` | Abrégé (VLA = villa) |
| `adresse_code_voie` | Code de la rue (code FANTOIR) | `7288` | 4 caractères |
| `code_postal` | Code postal | `75020` | |
| `code_commune` | Code INSEE de la commune | `75120` | À Paris, un code par arrondissement (75101 à 75120) |
| `nom_commune` | Nom de la commune | `Paris 20e Arrondissement` | |
| `code_departement` | Code du département | `75` | 2 ou 3 caractères |
| `ancien_code_commune` | Code de la commune d'origine, s'il a changé | | Rempli après une fusion de communes ; vide à Paris |
| `ancien_nom_commune` | Nom de la commune d'origine, s'il a changé | | Idem |

### La parcelle et la position

| Colonne | Signification | Exemple | Remarque |
|---|---|---|---|
| `id_parcelle` | Identifiant de la parcelle (14 caractères) | `75120000BM0133` | Département 75, commune 120, préfixe 000, section BM, parcelle 0133 |
| `ancien_id_parcelle` | Identifiant d'origine, s'il a changé | | |
| `numero_volume` | Numéro de volume | | Rare |
| `longitude`, `latitude` | Position du **centre de la parcelle** | `2.405228`, `48.868216` | Pas la position du bâtiment ; absentes si la parcelle n'a pas pu être localisée |

### Les lots

| Colonne | Signification | Remarque |
|---|---|---|
| `lot1_numero` à `lot5_numero` | Numéros des lots vendus | Seuls les 5 premiers lots sont indiqués |
| `lot1_surface_carrez` à `lot5_surface_carrez` | Surface Carrez de chaque lot | Souvent absente |
| `nombre_lots` | Nombre total de lots de la vente | Peut dépasser 5 |

### Le local

| Colonne | Signification | Exemple | Remarque |
|---|---|---|---|
| `code_type_local` | Code du type de local | `2` | 1 maison, 2 appartement, 3 dépendance, 4 local industriel ou commercial |
| `type_local` | Libellé du type de local | `Appartement` | Vide pour les lignes sans local (terrain seul) |
| `surface_reelle_bati` | Surface réelle bâtie du local, en m² | `86` | Vide pour les dépendances |
| `nombre_pieces_principales` | Nombre de pièces principales | `4` | 0 pour les dépendances |

### Le terrain

| Colonne | Signification | Exemple | Remarque |
|---|---|---|---|
| `code_nature_culture` | Code de l'usage du terrain | `S` | S sols, J jardins, AB terrains à bâtir... |
| `nature_culture` | Libellé de l'usage du terrain | `sols` | |
| `code_nature_culture_speciale` | Usage précis (code) | `JARD` | Très détaillé (jardin d'agrément, piscine, vignes AOC...) |
| `nature_culture_speciale` | Usage précis (libellé) | `Jardin d'agrément` | |
| `surface_terrain` | Surface du terrain, en m² | | Peut être répétée sur plusieurs lignes d'une même vente |

---

## 4. Ce que les données ne contiennent pas

- Les donations, successions et autres changements de propriétaire sans prix.
- La description du bien dans l'acte : étage, état, ascenseur, diagnostic énergétique.
- La correspondance entre lots et locaux.
- Les départements du Bas-Rhin, du Haut-Rhin et de la Moselle (régime foncier propre),
  ainsi que Mayotte. Les autres départements d'outre-mer sont présents.

## 5. Mises à jour

- Les données sont publiées deux fois par an (avril et octobre) et couvrent les cinq
  dernières années.
- À chaque publication, **toutes les années sont actualisées** : des ventes anciennes
  peuvent apparaître tardivement.
- Depuis octobre 2026, Etalab publie un fichier par année et un fichier sur 5 ans ;
  le découpage par département est conservé comme archive.
