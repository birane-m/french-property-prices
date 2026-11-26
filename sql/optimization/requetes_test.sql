-- Requêtes de test de l'étude d'optimisation.
-- La table interrogée est donnée par la variable psql « source » :
--   \set source analytics.vente_logement      (vue)
--   \set source analytics.vente_logement_mv   (vue matérialisée)

-- R1. Requête sélective : appartements de Paris par arrondissement en 2025
EXPLAIN (ANALYZE, BUFFERS)
SELECT code_commune,
       count(*) AS nb_ventes,
       percentile_cont(0.5) WITHIN GROUP (ORDER BY prix_m2) AS prix_m2_median
FROM :source
WHERE code_departement = '75'
  AND annee = 2025
  AND type_bien = 'Appartement'
  AND NOT aberrant
GROUP BY code_commune;

-- R2. Requête large : série trimestrielle nationale par type de bien
EXPLAIN (ANALYZE, BUFFERS)
SELECT trimestre,
       type_bien,
       count(*) AS nb_ventes,
       percentile_cont(0.5) WITHIN GROUP (ORDER BY prix_m2) AS prix_m2_median
FROM :source
WHERE NOT aberrant
GROUP BY trimestre, type_bien;
