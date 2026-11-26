-- Contrôles après chargement : chaque ligne doit afficher le statut OK.
-- Exécution : psql -d french_property_prices -f sql/checks/01_controles_chargement.sql

WITH controles AS (

    -- Import complet : autant de lignes chargées que de lignes dans chaque fichier
    SELECT 1 AS num, 'Import complet des fichiers' AS controle,
           sum(nb_lignes_fichier)::bigint AS attendu,
           (SELECT count(*) FROM raw.dvf) AS obtenu
    FROM raw.chargement

    -- Une vente dans core par id_mutation de chaque livraison
    UNION ALL
    SELECT 2, 'Nombre de ventes',
           (SELECT count(DISTINCT (c.livraison, d.id_mutation))
            FROM raw.dvf d JOIN raw.chargement c USING (id_chargement)),
           (SELECT count(*) FROM core.vente)

    -- Le prix est constant à l'intérieur d'une vente
    UNION ALL
    SELECT 3, 'Ventes avec plusieurs prix', 0,
           (SELECT count(*) FROM (
                SELECT 1 FROM raw.dvf
                GROUP BY id_chargement, id_mutation
                HAVING count(DISTINCT valeur_fonciere) > 1) AS t)

    -- La date est constante à l'intérieur d'une vente
    UNION ALL
    SELECT 4, 'Ventes avec plusieurs dates', 0,
           (SELECT count(*) FROM (
                SELECT 1 FROM raw.dvf
                GROUP BY id_chargement, id_mutation
                HAVING count(DISTINCT date_mutation) > 1) AS t)

    -- Chaque vente a au moins un local ou un terrain
    UNION ALL
    SELECT 5, 'Ventes sans local ni terrain', 0,
           (SELECT count(*) FROM core.vente v
            WHERE NOT EXISTS (SELECT 1 FROM core.local l WHERE l.id_vente = v.id_vente)
              AND NOT EXISTS (SELECT 1 FROM core.terrain t WHERE t.id_vente = v.id_vente))

    -- Chaque type de local présent dans raw se retrouve dans core
    UNION ALL
    SELECT 6, 'Types de local distincts',
           (SELECT count(DISTINCT code_type_local) FROM raw.dvf),
           (SELECT count(DISTINCT code_type_local) FROM core.local)

    -- Ventes sans prix (information : conservées, exclues des indicateurs)
    UNION ALL
    SELECT 7, 'Ventes sans prix (information)', NULL,
           (SELECT count(*) FROM core.vente WHERE valeur_fonciere IS NULL)

    -- Ventes à natures multiples (information : exclues des indicateurs de prix)
    UNION ALL
    SELECT 8, 'Ventes à natures multiples (information)', NULL,
           (SELECT count(*) FROM core.vente WHERE nature_multiple)
)
SELECT num, controle, attendu, obtenu,
       CASE
           WHEN attendu IS NULL THEN 'INFO'
           WHEN attendu = obtenu THEN 'OK'
           ELSE 'ÉCHEC'
       END AS statut
FROM controles
ORDER BY num;
