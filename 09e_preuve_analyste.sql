-- =====================================================================
-- 09e_preuve_analyste.sql  ·  L5 · Ce que voit l'analyste du siège
-- À exécuter avec la connexion G10-analyste_siege.
-- =====================================================================
SELECT USER AS COMPTE FROM DUAL;

-- Statistiques par site, sans aucune donnée personnelle
SELECT SITE, COUNT(*) AS NB_COMMANDES, SUM(MONTANT) AS CA
FROM   COOP.V_STATS_COMMANDES
WHERE  STATUT = 'CONFIRMEE'
GROUP  BY SITE ORDER BY SITE;

-- Les colonnes de la vue : ni nom, ni email, ni téléphone, ni identifiant client
SELECT column_name FROM all_tab_columns
WHERE  owner = 'COOP' AND table_name = 'V_STATS_COMMANDES' ORDER BY column_id;

-- Accès direct aux clients et aux commandes refusé : ORA-00942 attendu
SELECT COUNT(*) FROM COOP.CLIENT;
SELECT COUNT(*) FROM COOP.COMMANDE;
