-- Q4. Quel écart entre Paris, la petite couronne et la grande couronne ?
-- Appartements, ventes non aberrantes.

-- Par zone et par année
SELECT zone_idf,
       annee,
       count(*)                                                    AS nb_ventes,
       round(percentile_cont(0.5) WITHIN GROUP (ORDER BY prix_m2)) AS prix_m2_median
FROM analytics.vente_logement_mv
WHERE zone_idf IS NOT NULL
  AND type_bien = 'Appartement'
  AND NOT aberrant
GROUP BY zone_idf, annee
ORDER BY zone_idf, annee;

-- Paris par arrondissement, en 2025
SELECT v.code_commune,
       c.nom_commune,
       count(*)                                                      AS nb_ventes,
       round(percentile_cont(0.5) WITHIN GROUP (ORDER BY v.prix_m2)) AS prix_m2_median
FROM analytics.vente_logement_mv AS v
JOIN analytics.dim_commune AS c USING (code_commune)
WHERE v.code_departement = '75'
  AND v.annee = 2025
  AND v.type_bien = 'Appartement'
  AND NOT v.aberrant
GROUP BY v.code_commune, c.nom_commune
ORDER BY prix_m2_median DESC;
