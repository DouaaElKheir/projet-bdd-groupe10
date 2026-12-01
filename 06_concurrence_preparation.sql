-- =====================================================================
-- 06_concurrence_preparation.sql  ·  L4 · Anomalie de concurrence  ·  Groupe 10
-- À exécuter en COOP AVANT chaque démonstration (naïve puis corrigée).
-- Crée (ou remet à zéro) le panier de test 900100 : Le Mans, 1 SEULE place.
-- Démonstration :
--   1. ce script
--   2. 06_session_A_naive.sql dans la feuille A, puis tout de suite
--      06_session_B_naive.sql dans une feuille NON PARTAGÉE (session B)
--   3. 06_bilan.sql : 2 places confirmées pour 1 place -> SUR-RÉSERVATION
--   4. ce script de nouveau, puis 06_session_A_corrige.sql et 06_session_B_corrige.sql
--   5. 06_bilan.sql : 1 place confirmée, B refusée -> corrigé
--   6. 07_nettoyage_tests.sql
-- =====================================================================
DELETE FROM COMMANDE WHERE ID_PANIER = 900100;
DELETE FROM PANIER   WHERE ID_PANIER = 900100;
INSERT INTO PANIER (ID_PANIER, LIBELLE, CODE_CATEGORIE, ID_FERME, DEBUT, DUREE_MINUTES, CAPACITE, PRIX_UNITAIRE)
VALUES (900100, 'TEST concurrence Le Mans', 'mixte', 4, TRUNC(SYSDATE) + 30 + 10/24, 60, 1, 25);
COMMIT;
SELECT ID_PANIER, CAPACITE, PLACES_CONFIRMEES FROM PANIER WHERE ID_PANIER = 900100;
