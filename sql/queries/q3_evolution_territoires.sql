-- Q3. Où les prix ont-ils le plus augmenté ou baissé ?
-- Comparaison des années complètes 2022 et 2025, par département et type de bien.
-- Seuls les départements avec au moins 30 ventes chaque année sont comparés.

WITH par_annee AS (
    SELECT code_departement,
           type_bien,
           annee,
           count(*) AS nb_ventes,
           percentile_cont(0.5) WITHIN GROUP (ORDER BY prix_m2) AS prix_m2_median
    FROM analytics.vente_logement_mv
    WHERE annee IN (2022, 2025)
      AND NOT aberrant
    GROUP BY code_departement, type_bien, annee
    HAVING count(*) >= 30
)
SELECT a.code_departement,
       a.type_bien,
       round(a.prix_m2_median) AS median_2022,
       round(b.prix_m2_median) AS median_2025,
       round((100 * (b.prix_m2_median / a.prix_m2_median - 1))::numeric, 1) AS evolution_pct
FROM par_annee AS a
JOIN par_annee AS b
  ON b.code_departement = a.code_departement
 AND b.type_bien = a.type_bien
 AND b.annee = 2025
WHERE a.annee = 2022
ORDER BY evolution_pct;
