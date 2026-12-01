-- =====================================================================
-- 05_fiabilite.sql  ·  L4 · Fiabilité  ·  Groupe 10
-- À exécuter connecté en COOP, après 04_normalisation.sql.
--  - 3 triggers : contrôle RG9/RG10, journal d'audit, maintien de PLACES_CONFIRMEES
--  - package PKG_COMMANDE : commande groupée multi-sites tout ou rien, refus de
--    la sur-réservation, version « naïve » pour la démonstration de concurrence (06_*)
--  - tests sur des paniers de test, annulés à la fin (ROLLBACK) : les valeurs
--    de contrôle C1 à C9 ne changent pas.
-- Les procédures ne valident pas (pas de COMMIT) : c'est l'appelant qui décide.
-- =====================================================================
SET SERVEROUTPUT ON

BEGIN
  FOR o IN (SELECT object_name, object_type FROM user_objects
            WHERE (object_name, object_type) IN
                  (('PKG_COMMANDE','PACKAGE'), ('AUDIT_COMMANDE','TABLE'),
                   ('SEQ_COMMANDE','SEQUENCE'), ('SEQ_GROUPE','SEQUENCE'))) LOOP
    EXECUTE IMMEDIATE 'DROP ' || o.object_type || ' ' || o.object_name
                      || CASE WHEN o.object_type = 'TABLE' THEN ' PURGE' END;
  END LOOP;
END;
/

-- ---------- Séquences (après les identifiants des CSV) ----------
DECLARE
  v_debut NUMBER;
BEGIN
  SELECT GREATEST(NVL((SELECT MAX(ID_COMMANDE) FROM COMMANDE), 0),
                  NVL((SELECT MAX(ID_COMMANDE) FROM REJET_COMMANDE), 0)) + 1
  INTO   v_debut FROM DUAL;
  EXECUTE IMMEDIATE 'CREATE SEQUENCE SEQ_COMMANDE START WITH ' || v_debut;
END;
/
CREATE SEQUENCE SEQ_GROUPE START WITH 1;

-- ---------- Journal d'audit ----------
CREATE TABLE AUDIT_COMMANDE (
    ID_AUDIT          NUMBER GENERATED ALWAYS AS IDENTITY CONSTRAINT PK_AUDIT PRIMARY KEY,
    DATE_ACTION       TIMESTAMP     DEFAULT SYSTIMESTAMP CONSTRAINT NN_AUDIT_DATE NOT NULL,
    UTILISATEUR       VARCHAR2(128) DEFAULT SYS_CONTEXT('USERENV','SESSION_USER')
                                    CONSTRAINT NN_AUDIT_USER NOT NULL,
    ACTION            VARCHAR2(6)   CONSTRAINT NN_AUDIT_ACTION NOT NULL,
    ID_COMMANDE       NUMBER(10),
    ID_PANIER         NUMBER(8),
    ANCIEN_STATUT     VARCHAR2(10),
    NOUVEAU_STATUT    VARCHAR2(10),
    ANCIENNES_PLACES  NUMBER(2),
    NOUVELLES_PLACES  NUMBER(2),
    CONSTRAINT CK_AUDIT_ACTION CHECK (ACTION IN ('INSERT','UPDATE','DELETE'))
);

-- ---------- Trigger 1 : RG9 (date) et RG10 (montant) ----------
CREATE OR REPLACE TRIGGER TRG_COMMANDE_CONTROLE
BEFORE INSERT OR UPDATE OF ID_PANIER, DATE_COMMANDE, NB_PLACES, MONTANT ON COMMANDE
FOR EACH ROW
DECLARE
  v_debut PANIER.DEBUT%TYPE;
  v_prix  PANIER.PRIX_UNITAIRE%TYPE;
BEGIN
  BEGIN
    SELECT DEBUT, PRIX_UNITAIRE INTO v_debut, v_prix
    FROM   PANIER WHERE ID_PANIER = :NEW.ID_PANIER;
  EXCEPTION WHEN NO_DATA_FOUND THEN
    RAISE_APPLICATION_ERROR(-20003, 'Panier ' || :NEW.ID_PANIER || ' inexistant');
  END;
  IF :NEW.DATE_COMMANDE > v_debut THEN
    RAISE_APPLICATION_ERROR(-20001, 'RG9 : commande passée le '
      || TO_CHAR(:NEW.DATE_COMMANDE, 'DD/MM/YYYY HH24:MI') || ', après le début du panier '
      || :NEW.ID_PANIER || ' (' || TO_CHAR(v_debut, 'DD/MM/YYYY HH24:MI') || ')');
  END IF;
  IF :NEW.MONTANT IS NULL THEN
    :NEW.MONTANT := :NEW.NB_PLACES * v_prix;          -- montant calculé
  ELSIF :NEW.MONTANT <> :NEW.NB_PLACES * v_prix THEN
    RAISE_APPLICATION_ERROR(-20002, 'RG10 : montant ' || :NEW.MONTANT || ' au lieu de '
      || :NEW.NB_PLACES || ' x ' || v_prix || ' = ' || (:NEW.NB_PLACES * v_prix));
  END IF;
END;
/

-- ---------- Trigger 2 : journal d'audit ----------
CREATE OR REPLACE TRIGGER TRG_COMMANDE_AUDIT
AFTER INSERT OR UPDATE OR DELETE ON COMMANDE
FOR EACH ROW
DECLARE
  v_action AUDIT_COMMANDE.ACTION%TYPE;
BEGIN
  v_action := CASE WHEN INSERTING THEN 'INSERT' WHEN UPDATING THEN 'UPDATE' ELSE 'DELETE' END;
  INSERT INTO AUDIT_COMMANDE (ACTION, ID_COMMANDE, ID_PANIER, ANCIEN_STATUT, NOUVEAU_STATUT,
                              ANCIENNES_PLACES, NOUVELLES_PLACES)
  VALUES (v_action, NVL(:NEW.ID_COMMANDE, :OLD.ID_COMMANDE), NVL(:NEW.ID_PANIER, :OLD.ID_PANIER),
          :OLD.STATUT, :NEW.STATUT, :OLD.NB_PLACES, :NEW.NB_PLACES);
END;
/

-- ---------- Trigger 3 : maintien de la dénormalisation PLACES_CONFIRMEES (L3) ----------
CREATE OR REPLACE TRIGGER TRG_COMMANDE_PLACES
AFTER INSERT OR DELETE OR UPDATE OF STATUT, NB_PLACES, ID_PANIER ON COMMANDE
FOR EACH ROW
BEGIN
  IF :OLD.STATUT = 'CONFIRMEE' THEN
    UPDATE PANIER SET PLACES_CONFIRMEES = PLACES_CONFIRMEES - :OLD.NB_PLACES
    WHERE  ID_PANIER = :OLD.ID_PANIER;
  END IF;
  IF :NEW.STATUT = 'CONFIRMEE' THEN
    UPDATE PANIER SET PLACES_CONFIRMEES = PLACES_CONFIRMEES + :NEW.NB_PLACES
    WHERE  ID_PANIER = :NEW.ID_PANIER;
  END IF;
END;
/

-- ---------- Package ----------
CREATE OR REPLACE PACKAGE PKG_COMMANDE AS
  -- Commande groupée multi-sites, tout ou rien (RG13), sans sur-réservation (RG14).
  -- p_paniers(i) est commandé pour p_places(i) places.
  PROCEDURE PASSER_COMMANDE_GROUPEE (p_id_client   IN  NUMBER,
                                     p_paniers     IN  SYS.ODCINUMBERLIST,
                                     p_places      IN  SYS.ODCINUMBERLIST,
                                     p_id_groupe   OUT VARCHAR2);
  -- Commande simple, sûre : verrouille le panier avant de vérifier la capacité.
  PROCEDURE PASSER_COMMANDE (p_id_client IN NUMBER, p_id_panier IN NUMBER, p_places IN NUMBER,
                             p_id_commande OUT NUMBER, p_pause IN NUMBER DEFAULT 0);
  -- Version NAÏVE (démonstration 06_*) : lit sans verrou, attend, puis insère.
  PROCEDURE PASSER_COMMANDE_NAIVE (p_id_client IN NUMBER, p_id_panier IN NUMBER, p_places IN NUMBER,
                                   p_id_commande OUT NUMBER, p_pause IN NUMBER DEFAULT 0);
  PROCEDURE ANNULER_COMMANDE (p_id_commande IN NUMBER);
  FUNCTION  PLACES_RESTANTES (p_id_panier IN NUMBER) RETURN NUMBER;
END PKG_COMMANDE;
/

CREATE OR REPLACE PACKAGE BODY PKG_COMMANDE AS

  -- Verrouille la ligne du panier (FOR UPDATE) puis vérifie la capacité.
  PROCEDURE VERIFIER_CAPACITE (p_id_panier IN NUMBER, p_places IN NUMBER) IS
    v_capacite PANIER.CAPACITE%TYPE;
    v_occupees PANIER.PLACES_CONFIRMEES%TYPE;
  BEGIN
    SELECT CAPACITE, PLACES_CONFIRMEES INTO v_capacite, v_occupees
    FROM   PANIER WHERE ID_PANIER = p_id_panier
    FOR UPDATE;
    IF v_occupees + p_places > v_capacite THEN
      RAISE_APPLICATION_ERROR(-20010, 'Sur-réservation refusée : panier ' || p_id_panier || ', '
        || GREATEST(v_capacite - v_occupees, 0) || ' place(s) restante(s), ' || p_places || ' demandée(s)');
    END IF;
  EXCEPTION WHEN NO_DATA_FOUND THEN
    RAISE_APPLICATION_ERROR(-20003, 'Panier ' || p_id_panier || ' inexistant');
  END VERIFIER_CAPACITE;

  FUNCTION INSERER (p_id_client NUMBER, p_id_panier NUMBER, p_places NUMBER,
                    p_id_groupe VARCHAR2) RETURN NUMBER IS
    v_id COMMANDE.ID_COMMANDE%TYPE := SEQ_COMMANDE.NEXTVAL;
  BEGIN
    -- MONTANT NULL : calculé par TRG_COMMANDE_CONTROLE (RG10)
    INSERT INTO COMMANDE (ID_COMMANDE, ID_CLIENT, ID_PANIER, DATE_COMMANDE, NB_PLACES,
                          MONTANT, STATUT, ID_GROUPE)
    VALUES (v_id, p_id_client, p_id_panier, SYSDATE, p_places, NULL, 'CONFIRMEE', p_id_groupe);
    RETURN v_id;
  END INSERER;

  PROCEDURE PASSER_COMMANDE_GROUPEE (p_id_client IN NUMBER, p_paniers IN SYS.ODCINUMBERLIST,
                                     p_places IN SYS.ODCINUMBERLIST, p_id_groupe OUT VARCHAR2) IS
    v_id NUMBER;
  BEGIN
    IF p_paniers IS NULL OR p_places IS NULL OR p_paniers.COUNT = 0
       OR p_paniers.COUNT <> p_places.COUNT THEN
      RAISE_APPLICATION_ERROR(-20011, 'Listes de paniers et de places vides ou de tailles différentes');
    END IF;

    SAVEPOINT SP_GROUPE;
    p_id_groupe := 'W' || LPAD(SEQ_GROUPE.NEXTVAL, 8, '0');
    INSERT INTO GROUPE_COMMANDE (ID_GROUPE, DATE_CREATION) VALUES (p_id_groupe, SYSDATE);

    -- 1. Verrouillage de tous les paniers, dans l'ordre croissant des identifiants :
    --    deux commandes groupées sur les mêmes paniers ne peuvent pas s'interbloquer.
    FOR r IN (SELECT ID_PANIER FROM PANIER
              WHERE  ID_PANIER IN (SELECT COLUMN_VALUE FROM TABLE(p_paniers))
              ORDER  BY ID_PANIER
              FOR UPDATE) LOOP
      NULL;
    END LOOP;

    -- 2. Contrôle et insertion ligne par ligne ; la première erreur annule tout le groupe.
    FOR i IN 1 .. p_paniers.COUNT LOOP
      VERIFIER_CAPACITE(p_paniers(i), p_places(i));
      v_id := INSERER(p_id_client, p_paniers(i), p_places(i), p_id_groupe);
    END LOOP;
  EXCEPTION
    WHEN OTHERS THEN
      ROLLBACK TO SP_GROUPE;          -- tout ou rien
      p_id_groupe := NULL;
      RAISE;
  END PASSER_COMMANDE_GROUPEE;

  PROCEDURE PASSER_COMMANDE (p_id_client IN NUMBER, p_id_panier IN NUMBER, p_places IN NUMBER,
                             p_id_commande OUT NUMBER, p_pause IN NUMBER DEFAULT 0) IS
  BEGIN
    VERIFIER_CAPACITE(p_id_panier, p_places);          -- verrou posé ici
    IF p_pause > 0 THEN DBMS_SESSION.SLEEP(p_pause); END IF;
    p_id_commande := INSERER(p_id_client, p_id_panier, p_places, NULL);
  END PASSER_COMMANDE;

  PROCEDURE PASSER_COMMANDE_NAIVE (p_id_client IN NUMBER, p_id_panier IN NUMBER, p_places IN NUMBER,
                                   p_id_commande OUT NUMBER, p_pause IN NUMBER DEFAULT 0) IS
    v_capacite PANIER.CAPACITE%TYPE;
    v_occupees PANIER.PLACES_CONFIRMEES%TYPE;
  BEGIN
    SELECT CAPACITE, PLACES_CONFIRMEES INTO v_capacite, v_occupees   -- lecture SANS verrou
    FROM   PANIER WHERE ID_PANIER = p_id_panier;
    IF v_occupees + p_places > v_capacite THEN
      RAISE_APPLICATION_ERROR(-20010, 'Sur-réservation refusée : panier ' || p_id_panier);
    END IF;
    IF p_pause > 0 THEN DBMS_SESSION.SLEEP(p_pause); END IF;  -- fenêtre de concurrence
    p_id_commande := INSERER(p_id_client, p_id_panier, p_places, NULL);
  END PASSER_COMMANDE_NAIVE;

  PROCEDURE ANNULER_COMMANDE (p_id_commande IN NUMBER) IS
  BEGIN
    UPDATE COMMANDE SET STATUT = 'ANNULEE'
    WHERE  ID_COMMANDE = p_id_commande AND STATUT = 'CONFIRMEE';
    IF SQL%ROWCOUNT = 0 THEN
      RAISE_APPLICATION_ERROR(-20012, 'Commande ' || p_id_commande || ' inexistante ou déjà annulée');
    END IF;
  END ANNULER_COMMANDE;

  FUNCTION PLACES_RESTANTES (p_id_panier IN NUMBER) RETURN NUMBER IS
    v NUMBER;
  BEGIN
    SELECT CAPACITE - PLACES_CONFIRMEES INTO v FROM PANIER WHERE ID_PANIER = p_id_panier;
    RETURN v;
  END PLACES_RESTANTES;

END PKG_COMMANDE;
/

SELECT object_name, object_type, status FROM user_objects
WHERE  object_name IN ('PKG_COMMANDE','TRG_COMMANDE_CONTROLE','TRG_COMMANDE_AUDIT','TRG_COMMANDE_PLACES')
ORDER  BY object_name, object_type;

-- =====================================================================
-- TESTS (annulés par le ROLLBACK final)
-- Paniers de test : 900001 à Angers (4 places), 900002 à Laval (2 places),
-- début dans 30 jours ; client 1.
-- =====================================================================
INSERT INTO PANIER (ID_PANIER, LIBELLE, CODE_CATEGORIE, ID_FERME, DEBUT, DUREE_MINUTES, CAPACITE, PRIX_UNITAIRE)
VALUES (900001, 'TEST panier Angers', 'fruits', 2, TRUNC(SYSDATE) + 30 + 10/24, 60, 4, 20);
INSERT INTO PANIER (ID_PANIER, LIBELLE, CODE_CATEGORIE, ID_FERME, DEBUT, DUREE_MINUTES, CAPACITE, PRIX_UNITAIRE)
VALUES (900002, 'TEST panier Laval', 'viande', 3, TRUNC(SYSDATE) + 30 + 10/24, 60, 2, 30);

DECLARE
  v_groupe VARCHAR2(10);
  v_n      NUMBER;
  PROCEDURE afficher(p VARCHAR2) IS BEGIN DBMS_OUTPUT.PUT_LINE(p); END;
BEGIN
  -- T1 : commande groupée sur deux sites, places disponibles -> acceptée
  PKG_COMMANDE.PASSER_COMMANDE_GROUPEE(1, SYS.ODCINUMBERLIST(900001, 900002),
                                       SYS.ODCINUMBERLIST(3, 2), v_groupe);
  SELECT COUNT(*) INTO v_n FROM COMMANDE WHERE ID_GROUPE = v_groupe;
  afficher('T1 OK   groupe ' || v_groupe || ' : ' || v_n || ' commandes ; places restantes Angers='
           || PKG_COMMANDE.PLACES_RESTANTES(900001) || ', Laval=' || PKG_COMMANDE.PLACES_RESTANTES(900002));

  -- T2 : 1 place à Angers (possible) + 1 place à Laval (complet) -> tout est refusé
  BEGIN
    PKG_COMMANDE.PASSER_COMMANDE_GROUPEE(1, SYS.ODCINUMBERLIST(900001, 900002),
                                         SYS.ODCINUMBERLIST(1, 1), v_groupe);
    afficher('T2 ÉCHEC : la commande aurait dû être refusée');
  EXCEPTION WHEN OTHERS THEN
    afficher('T2 OK   refus : ' || SQLERRM);
    afficher('        tout ou rien : places restantes Angers=' || PKG_COMMANDE.PLACES_RESTANTES(900001)
             || ' (toujours 1)');
  END;

  -- T3 : RG9, commande passée après le début du panier
  BEGIN
    INSERT INTO COMMANDE (ID_COMMANDE, ID_CLIENT, ID_PANIER, DATE_COMMANDE, NB_PLACES, MONTANT, STATUT)
    VALUES (SEQ_COMMANDE.NEXTVAL, 1, 900001, SYSDATE + 60, 1, NULL, 'CONFIRMEE');
    afficher('T3 ÉCHEC');
  EXCEPTION WHEN OTHERS THEN afficher('T3 OK   ' || SQLERRM);
  END;

  -- T4 : RG10, montant faux
  BEGIN
    INSERT INTO COMMANDE (ID_COMMANDE, ID_CLIENT, ID_PANIER, DATE_COMMANDE, NB_PLACES, MONTANT, STATUT)
    VALUES (SEQ_COMMANDE.NEXTVAL, 1, 900001, SYSDATE, 1, 5, 'CONFIRMEE');
    afficher('T4 ÉCHEC');
  EXCEPTION WHEN OTHERS THEN afficher('T4 OK   ' || SQLERRM);
  END;

  -- T5 : annulation -> la place est rendue, l'audit trace l'UPDATE
  SELECT MIN(ID_COMMANDE) INTO v_n FROM COMMANDE WHERE ID_PANIER = 900002;
  PKG_COMMANDE.ANNULER_COMMANDE(v_n);
  afficher('T5 OK   commande ' || v_n || ' annulée ; places restantes Laval='
           || PKG_COMMANDE.PLACES_RESTANTES(900002));
END;
/

-- Ce qu'a enregistré le journal d'audit pendant les tests
SELECT ID_AUDIT, TO_CHAR(DATE_ACTION, 'HH24:MI:SS') AS HEURE, UTILISATEUR, ACTION,
       ID_COMMANDE, ID_PANIER, ANCIEN_STATUT, NOUVEAU_STATUT, ANCIENNES_PLACES, NOUVELLES_PLACES
FROM   AUDIT_COMMANDE
WHERE  ID_PANIER IN (900001, 900002)
ORDER  BY ID_AUDIT;

ROLLBACK;

-- Vérification : les tests n'ont rien laissé
SELECT (SELECT COUNT(*) FROM PANIER   WHERE ID_PANIER IN (900001, 900002)) AS PANIERS_TEST,
       (SELECT COUNT(*) FROM COMMANDE WHERE ID_PANIER IN (900001, 900002)) AS COMMANDES_TEST,
       (SELECT COUNT(*) FROM COMMANDE) AS COMMANDES_TOTAL
FROM   DUAL;
