-- =====================================================================
-- 09d_preuve_agent.sql  ·  L5 · Ce que voit un agent de site
-- À exécuter avec la connexion G10-agent_angers, puis G10-agent_laval
-- (et en COOP pour la référence : rien n'y est filtré).
-- =====================================================================
SELECT USER AS COMPTE,
       (SELECT COUNT(*)     FROM COOP.COMMANDE) AS COMMANDES_VISIBLES,
       (SELECT COUNT(*)     FROM COOP.CLIENT)   AS CLIENTS_VISIBLES,
       (SELECT COUNT(EMAIL) FROM COOP.CLIENT)   AS EMAILS_VISIBLES
FROM   DUAL;

-- Un client du Mans (id 1, site 4) et un client d'Angers (id 3, site 2)
SELECT ID_CLIENT, NOM, PRENOM, EMAIL, TELEPHONE, ID_FERME
FROM   COOP.CLIENT WHERE ID_CLIENT IN (1, 3) ORDER BY ID_CLIENT;

-- Les commandes visibles, par site du panier
SELECT p.ID_FERME, COUNT(*) AS NB_COMMANDES
FROM   COOP.COMMANDE c JOIN COOP.PANIER p ON p.ID_PANIER = c.ID_PANIER
GROUP  BY p.ID_FERME ORDER BY p.ID_FERME;

-- La vue statistique n'est pas accordée aux agents : ORA-00942 attendu
SELECT COUNT(*) FROM COOP.V_STATS_COMMANDES;
