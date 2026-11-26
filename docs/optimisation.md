# Étude d'optimisation

Cette étude mesure l'effet de plusieurs optimisations sur les temps de réponse de la base,
avec les données complètes (juillet 2021 à juin 2026 : 7,3 millions de ventes,
11,8 millions de locaux). Chaque optimisation est appliquée seule et mesurée avec
`EXPLAIN (ANALYZE, BUFFERS)`.

Les scripts sont dans `sql/optimization/` et les sorties complètes dans
`reports/optimisation/`.

## Conditions de mesure

- Ordinateur portable personnel (16 Go de RAM, disque SSD), PostgreSQL 16, réglages par défaut.
- Une seule exécution par mesure : les temps dépendent de l'état du cache (données déjà en
  mémoire ou non). Ils servent à comparer les situations entre elles, pas comme des
  performances absolues.
- Données réelles uniquement, sans données synthétiques.

## Requêtes de test

| Requête | Description | Lignes utiles |
|---|---|---|
| R1 (sélective) | Prix médian des appartements de Paris par arrondissement en 2025 | 29 418 sur 4,2 millions (0,7 %) |
| R2 (large) | Série trimestrielle nationale par type de bien | 4,2 millions (toutes) |

## Résultats

| Expérience | R1 | R2 | Coût |
|---|---|---|---|
| 1. Référence (vue `analytics.vente_logement`) | 113,8 s | 154,8 s | |
| 2. Index sur les clés étrangères de `core` | 111,1 s | 155,0 s | 883 Mo, 38 s de création |
| 3. Vue matérialisée | 0,47 s | 2,5 s | 461 Mo, 140 s de création ou de rafraîchissement |
| 4. Index (département, année) sur la vue matérialisée | 0,022 s | | 28 Mo, 1,2 s de création |

Expérience 5, partitionnement par année, sur une requête filtrée sur l'année 2025 :

| Table | Temps | Pages lues |
|---|---|---|
| Vue matérialisée (sans index sur l'année seule) | 973 ms | 59 008 |
| Table partitionnée par année | 408 ms | 11 418 |

**Au total, R1 passe de 113,8 s à 22 ms, soit environ 5 000 fois plus rapide.**

## Analyse

### 1. Référence : pourquoi la vue est lente
La vue recalcule tout à chaque requête : la composition de chaque vente (regroupement des
11,8 millions de locaux), les jointures avec les ventes, les parcelles et les communes, puis
le classement par fenêtrage pour repérer les valeurs aberrantes.

Le plan d'exécution montre trois problèmes :
- **Une estimation très fausse** : PostgreSQL prévoit 11 ventes après le filtre sur la
  composition, alors qu'il y en a 4,4 millions. Il choisit donc des boucles imbriquées
  (`Nested Loop`), adaptées à quelques lignes, et effectue plus de 4 millions de recherches
  par index à chaque jointure.
- **Un filtre appliqué trop tard** : le filtre sur Paris n'intervient qu'à la jointure avec
  les communes, après tout le travail sur la France entière.
- **Des tris sur le disque** : la mémoire de travail par défaut (4 Mo) ne suffit pas, et les
  tris débordent sur le disque (`external merge`).

### 2. Index sur les clés étrangères : aucun gain
Les temps ne changent pas. Ces requêtes lisent toutes les ventes : un index n'aide que
lorsqu'on recherche une petite partie des lignes. Les jointures utilisent déjà les index des
clés primaires. Ces index restent utiles pour d'autres usages (afficher les locaux d'une
vente, supprimer une vente et ses locaux en cascade), mais ils n'accélèrent pas les analyses.

### 3. Vue matérialisée : le gain principal
Le résultat de la vue est calculé une fois et stocké (4,2 millions de lignes, 461 Mo).
Les requêtes le lisent directement : R1 devient 244 fois plus rapide, R2 62 fois.
Le coût est reporté au rafraîchissement (140 s), à faire après chaque chargement de données,
soit deux fois par an.

### 4. Index sur la vue matérialisée : lire seulement ce qui est utile
Sans index, R1 lit toute la vue matérialisée (`Seq Scan`, 59 128 pages) pour n'en garder
que 0,7 %. Avec l'index (département, année), elle ne lit que 467 pages (`Index Scan`) :
le temps passe de 198 ms à 22 ms.

**L'ordre des colonnes compte** : une requête filtrée sur l'année seule n'utilise pas cet
index, car sa première colonne (le département) n'est pas filtrée. PostgreSQL lit alors
toute la table.

### 5. Partitionnement : lire une seule année
Avec une partition par année, une requête sur 2025 ne lit que la partition 2025
(élagage des partitions) : 5 fois moins de pages et un temps divisé par 2,4.
Le partitionnement facilite aussi la gestion : détacher une année entière prend 2 ms.

## Décisions

- Les analyses et le tableau de bord lisent la **vue matérialisée**
  `analytics.vente_logement_mv`, avec l'index (département, année). Elle est rafraîchie
  après chaque chargement.
- Les **index sur les clés étrangères** sont conservés pour les opérations sur les ventes
  (suppression en cascade, consultation du détail d'une vente), en sachant qu'ils
  n'accélèrent pas les analyses.
- Le **partitionnement** n'est pas retenu pour la vue matérialisée : PostgreSQL ne permet pas
  de partitionner une vue matérialisée, et le gain (×2,4 sur les filtres par année) ne
  justifie pas de gérer une table partitionnée à reconstruire à chaque chargement, avec
  seulement six années. Il deviendrait pertinent si l'historique s'allongeait.

## Pistes non explorées

- Augmenter la mémoire de travail (`work_mem`) pour éviter les tris sur le disque de R2.
- Corriger l'estimation du nombre de lignes dans la vue, par exemple en stockant la
  composition des ventes dans une table intermédiaire avec ses statistiques.
