-- =====================================================================
-- 10f_reprise.sql  ·  L6 · Reprise après la panne de Laval
-- À exécuter connecté en COOP, après 10e_reprise_system.sql.
-- =====================================================================
SET SERVEROUTPUT ON
COMMIT;
BEGIN EXECUTE IMMEDIATE 'ALTER SESSION CLOSE DATABASE LINK LNK_LAVAL';
EXCEPTION WHEN OTHERS THEN NULL; END;
/

-- 1. Laval répond de nouveau
SELECT f.VILLE AS SITE, PKG_DISTRIBUTION.ETAT_SITE(f.ID_FERME) AS ETAT
FROM   FERME f WHERE f.ROLE = 'SITE' ORDER BY f.ID_FERME;

-- 2. Les commandes mises en attente sont rejouées sur le site
DECLARE n NUMBER;
BEGIN
  PKG_DISTRIBUTION.REJOUER_ATTENTE(n);
  COMMIT;
  DBMS_OUTPUT.PUT_LINE(n || ' commande(s) rejouée(s) sur leur site');
END;
/
SELECT COUNT(*) AS RESTE_EN_ATTENTE FROM COMMANDE_EN_ATTENTE;

-- 3. La vue globale fonctionne de nouveau ; les 2 commandes de test y figurent
SELECT ID_SITE, COUNT(*) AS NB FROM V_COMMANDE_GLOBALE GROUP BY ID_SITE ORDER BY ID_SITE;
SELECT ID_COMMANDE, ID_SITE, ID_CLIENT, ID_PANIER, TO_CHAR(DATE_COMMANDE, 'HH24:MI:SS') AS HEURE, STATUT
FROM   V_COMMANDE_GLOBALE
WHERE  ID_COMMANDE > (SELECT GREATEST((SELECT MAX(ID_COMMANDE) FROM COMMANDE),
                                      (SELECT MAX(ID_COMMANDE) FROM REJET_COMMANDE)) FROM DUAL)
ORDER  BY ID_COMMANDE;

-- 4. Nettoyage des commandes de test : les fragments redeviennent identiques à COOP
DECLARE
  v_max NUMBER;
BEGIN
  -- identifiants des CSV : jusqu'au plus grand de COMMANDE et REJET_COMMANDE
  SELECT GREATEST((SELECT MAX(ID_COMMANDE) FROM COMMANDE),
                  (SELECT MAX(ID_COMMANDE) FROM REJET_COMMANDE)) INTO v_max FROM DUAL;
  FOR site IN 2 .. 4 LOOP
    EXECUTE IMMEDIATE 'DELETE FROM COMMANDE@' || PKG_DISTRIBUTION.LIEN(site)
                   || ' WHERE ID_COMMANDE > :1' USING v_max;
  END LOOP;
  COMMIT;
END;
/
SELECT COUNT(*) AS COMMANDES_GLOBALES FROM V_COMMANDE_GLOBALE;
