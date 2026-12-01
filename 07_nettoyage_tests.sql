-- 07_nettoyage_tests.sql · supprime le panier de test 900100 et ses commandes
-- (les lignes d'AUDIT_COMMANDE restent : c'est le rôle d'un journal).
DELETE FROM COMMANDE WHERE ID_PANIER = 900100;
DELETE FROM PANIER   WHERE ID_PANIER = 900100;
COMMIT;
SELECT COUNT(*) AS COMMANDES_TOTAL FROM COMMANDE;
