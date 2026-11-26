-- Q1. Quel est le prix médian au m² par département, commune et type de bien ?
-- Périmètre : année complète la plus récente (2025), ventes non aberrantes.
-- Une médiane n'est affichée que si elle repose sur au moins 30 ventes (point P5).

-- Par département et type de bien
SELECT code_departement,
       type_bien,
       count(*)                                                    AS nb_ventes,
       round(percentile_cont(0.5) WITHIN GROUP (ORDER BY prix_m2)) AS prix_m2_median
FROM analytics.vente_logement_mv
WHERE annee = 2025
  AND NOT aberrant
GROUP BY code_departement, type_bien
HAVING count(*) >= 30
ORDER BY code_departement, type_bien;

-- Les 20 communes où les appartements sont les plus chers
SELECT v.code_commune,
       c.nom_commune,
       count(*)                                                      AS nb_ventes,
       round(percentile_cont(0.5) WITHIN GROUP (ORDER BY v.prix_m2)) AS prix_m2_median
FROM analytics.vente_logement_mv AS v
JOIN analytics.dim_commune AS c USING (code_commune)
WHERE v.annee = 2025
  AND v.type_bien = 'Appartement'
  AND NOT v.aberrant
GROUP BY v.code_commune, c.nom_commune
HAVING count(*) >= 30
ORDER BY prix_m2_median DESC
LIMIT 20;
