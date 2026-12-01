-- =====================================================================
-- 10d_pendant_panne.sql  ·  L6 · Fonctionnement pendant la panne de Laval
-- À exécuter connecté en COOP, après 10c_panne_system.sql.
-- =====================================================================
SET SERVEROUTPUT ON
COMMIT;
BEGIN EXECUTE IMMEDIATE 'ALTER SESSION CLOSE DATABASE LINK LNK_LAVAL';
EXCEPTION WHEN OTHERS THEN NULL; END;
/

-- 1. La vue globale échoue : un fragment manque (erreur attendue)
SELECT COUNT(*) FROM V_COMMANDE_GLOBALE;

-- 2. Les autres sites continuent de répondre (mode dégradé)
SELECT f.VILLE AS SITE, PKG_DISTRIBUTION.ETAT_SITE(f.ID_FERME) AS ETAT
FROM   FERME f WHERE f.ROLE = 'SITE' ORDER BY f.ID_FERME;

-- 3. Commandes passées pendant la panne : Angers est servie, Laval est mise en attente
DECLARE
  v_res VARCHAR2(400);
  v_angers NUMBER; v_laval NUMBER;
BEGIN
  SELECT MIN(ID_PANIER) INTO v_angers FROM PANIER WHERE ID_FERME = 2 AND DEBUT > SYSDATE;
  SELECT MIN(ID_PANIER) INTO v_laval  FROM PANIER WHERE ID_FERME = 3 AND DEBUT > SYSDATE;
  PKG_DISTRIBUTION.PASSER_COMMANDE_SITE(3, v_angers, 2, 1, v_res);
  DBMS_OUTPUT.PUT_LINE('Angers : ' || v_res);
  PKG_DISTRIBUTION.PASSER_COMMANDE_SITE(3, v_laval, 3, 1, v_res);
  DBMS_OUTPUT.PUT_LINE('Laval  : ' || v_res);
  COMMIT;
END;
/
SELECT ID_COMMANDE, ID_SITE, ID_PANIER, TO_CHAR(DATE_COMMANDE, 'HH24:MI:SS') AS HEURE, MOTIF
FROM   COMMANDE_EN_ATTENTE ORDER BY ID_COMMANDE;
