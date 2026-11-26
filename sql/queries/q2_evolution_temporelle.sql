-- Q2. Comment les prix et le nombre de ventes ont-ils évolué depuis 2021 ?
-- Série trimestrielle nationale, par type de bien, ventes non aberrantes.
-- Attention : le 3e trimestre 2021 est le premier disponible, et les derniers trimestres
-- peuvent être incomplets (ventes publiées avec retard).

SELECT trimestre,
       type_bien,
       count(*)                                                    AS nb_ventes,
       round(percentile_cont(0.5) WITHIN GROUP (ORDER BY prix_m2)) AS prix_m2_median
FROM analytics.vente_logement_mv
WHERE NOT aberrant
GROUP BY trimestre, type_bien
ORDER BY type_bien, trimestre;
