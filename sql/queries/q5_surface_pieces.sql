-- Q5. Comment la surface et le nombre de pièces influencent-ils le prix au m² ?
-- Appartements, année 2025, ventes non aberrantes. Il s'agit d'une association
-- observée, pas d'un effet causal (la localisation joue aussi).

-- Par tranche de surface, en France et à Paris
SELECT CASE
           WHEN surface < 20  THEN '1. moins de 20 m²'
           WHEN surface < 40  THEN '2. 20 à 39 m²'
           WHEN surface < 60  THEN '3. 40 à 59 m²'
           WHEN surface < 80  THEN '4. 60 à 79 m²'
           WHEN surface < 100 THEN '5. 80 à 99 m²'
           ELSE                    '6. 100 m² et plus'
       END AS tranche_surface,
       count(*) AS nb_ventes_france,
       round(percentile_cont(0.5) WITHIN GROUP (ORDER BY prix_m2)) AS median_france,
       count(*) FILTER (WHERE code_departement = '75') AS nb_ventes_paris,
       round(percentile_cont(0.5) WITHIN GROUP (ORDER BY prix_m2)
             FILTER (WHERE code_departement = '75')) AS median_paris
FROM analytics.vente_logement_mv
WHERE annee = 2025
  AND type_bien = 'Appartement'
  AND NOT aberrant
GROUP BY tranche_surface
ORDER BY tranche_surface;

-- Par nombre de pièces principales
SELECT least(nb_pieces, 6) AS nb_pieces_6_plus,
       count(*) AS nb_ventes,
       round(percentile_cont(0.5) WITHIN GROUP (ORDER BY prix_m2)) AS prix_m2_median,
       round(percentile_cont(0.5) WITHIN GROUP (ORDER BY surface)) AS surface_mediane
FROM analytics.vente_logement_mv
WHERE annee = 2025
  AND type_bien = 'Appartement'
  AND NOT aberrant
  AND nb_pieces > 0
GROUP BY nb_pieces_6_plus
ORDER BY nb_pieces_6_plus;
