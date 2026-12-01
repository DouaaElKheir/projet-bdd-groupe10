-- =====================================================================
-- 09b_securite.sql  ·  L5 · Sécurité  ·  Groupe 10
-- À exécuter connecté en COOP, après 09a_securite_system.sql, puis lancer 09c en SYSTEM.
--  1. ROLE_ANALYSTE + vue V_STATS_COMMANDES sans aucune donnée personnelle
--  2. ROLE_AGENT_SITE : lecture des clients, paniers, commandes, passage de commande
--  3. Sécurité par ligne (VPD) : un agent ne voit que les commandes de SON site
--  4. Masquage de colonnes (VPD) : un agent voit tous les clients (pour servir un
--     client d'un autre site au comptoir) mais EMAIL et TELEPHONE seulement pour
--     les clients de son site ; ailleurs ces colonnes valent NULL.
-- COOP (propriétaire) et les comptes du siège (ID_FERME = 1) ne sont pas filtrés sur COMMANDE ;
-- l'analyste n'a de toute façon accès qu'à la vue V_STATS_COMMANDES.
-- =====================================================================

-- ---------- Nettoyage (rejouable) ----------
BEGIN
  FOR r IN (SELECT role FROM dba_roles WHERE role IN ('ROLE_ANALYSTE','ROLE_AGENT_SITE')) LOOP
    EXECUTE IMMEDIATE 'DROP ROLE ' || r.role;
  END LOOP;
  FOR t IN (SELECT table_name FROM user_tables WHERE table_name = 'UTILISATEUR_SITE') LOOP
    EXECUTE IMMEDIATE 'DROP TABLE UTILISATEUR_SITE PURGE';
  END LOOP;
END;
/

-- ---------- Rattachement des comptes à un site ----------
CREATE TABLE UTILISATEUR_SITE (
    USERNAME  VARCHAR2(128) CONSTRAINT PK_UTILISATEUR_SITE PRIMARY KEY,
    ID_FERME  NUMBER(3)     CONSTRAINT NN_UTIL_SITE_FERME NOT NULL
                            CONSTRAINT FK_UTIL_SITE_FERME REFERENCES FERME(ID_FERME)
);
INSERT INTO UTILISATEUR_SITE VALUES ('AGENT_ANGERS', 2);
INSERT INTO UTILISATEUR_SITE VALUES ('AGENT_LAVAL',  3);
INSERT INTO UTILISATEUR_SITE VALUES ('AGENT_LEMANS', 4);
INSERT INTO UTILISATEUR_SITE VALUES ('ANALYSTE_SIEGE', 1);   -- siège : toutes les lignes
COMMIT;

-- ---------- 1. Vue de restriction sans données personnelles ----------
-- Ni nom, ni prénom, ni email, ni téléphone, ni identifiant client :
-- l'analyste n'en a pas besoin pour ses statistiques (minimisation RGPD).
CREATE OR REPLACE VIEW V_STATS_COMMANDES AS
SELECT c.ID_COMMANDE, TRUNC(c.DATE_COMMANDE) AS JOUR_COMMANDE, c.NB_PLACES, c.MONTANT, c.STATUT,
       CASE WHEN c.ID_GROUPE IS NULL THEN 'N' ELSE 'O' END AS EST_GROUPEE,
       p.ID_PANIER, p.CODE_CATEGORIE AS CATEGORIE, p.DEBUT AS DEBUT_PANIER,
       f.VILLE AS SITE,
       fc.VILLE AS SITE_CLIENT
FROM   COMMANDE c
JOIN   PANIER p  ON p.ID_PANIER = c.ID_PANIER
JOIN   FERME  f  ON f.ID_FERME  = p.ID_FERME
JOIN   CLIENT cl ON cl.ID_CLIENT = c.ID_CLIENT
JOIN   FERME  fc ON fc.ID_FERME = cl.ID_FERME;

CREATE ROLE ROLE_ANALYSTE;
GRANT SELECT ON V_STATS_COMMANDES TO ROLE_ANALYSTE;
GRANT SELECT ON MV_CA_MOIS_SITE   TO ROLE_ANALYSTE;
GRANT ROLE_ANALYSTE TO analyste_siege;

-- ---------- 2. Rôle des agents de site ----------
CREATE ROLE ROLE_AGENT_SITE;
GRANT SELECT ON CLIENT    TO ROLE_AGENT_SITE;
GRANT SELECT ON PANIER    TO ROLE_AGENT_SITE;
GRANT SELECT ON FERME     TO ROLE_AGENT_SITE;
GRANT SELECT ON CATEGORIE TO ROLE_AGENT_SITE;
GRANT SELECT ON COMMANDE  TO ROLE_AGENT_SITE;
GRANT EXECUTE ON PKG_COMMANDE TO ROLE_AGENT_SITE;
GRANT ROLE_AGENT_SITE TO agent_angers, agent_laval, agent_lemans;

-- ---------- 3 et 4. Fonctions de politique VPD ----------
CREATE OR REPLACE PACKAGE PKG_SECURITE AS
  FUNCTION SITE_UTILISATEUR RETURN NUMBER;
  FUNCTION FILTRE_COMMANDE (p_schema IN VARCHAR2, p_objet IN VARCHAR2) RETURN VARCHAR2;
  FUNCTION MASQUE_CLIENT   (p_schema IN VARCHAR2, p_objet IN VARCHAR2) RETURN VARCHAR2;
END PKG_SECURITE;
/
CREATE OR REPLACE PACKAGE BODY PKG_SECURITE AS
  FUNCTION SITE_UTILISATEUR RETURN NUMBER IS
    v NUMBER;
  BEGIN
    SELECT ID_FERME INTO v FROM UTILISATEUR_SITE
    WHERE  USERNAME = SYS_CONTEXT('USERENV', 'SESSION_USER');
    RETURN v;
  EXCEPTION WHEN NO_DATA_FOUND THEN RETURN NULL;
  END;

  -- Lignes de COMMANDE visibles : celles des paniers du site de l'agent
  FUNCTION FILTRE_COMMANDE (p_schema IN VARCHAR2, p_objet IN VARCHAR2) RETURN VARCHAR2 IS
  BEGIN
    IF SYS_CONTEXT('USERENV', 'SESSION_USER') = 'COOP' OR SITE_UTILISATEUR = 1 THEN
      RETURN NULL;                                   -- propriétaire ou siège : pas de filtre
    ELSIF SITE_UTILISATEUR IS NULL THEN
      RETURN '1 = 0';                                -- compte non rattaché : rien
    ELSE
      RETURN 'ID_PANIER IN (SELECT ID_PANIER FROM COOP.PANIER WHERE ID_FERME = '
             || SITE_UTILISATEUR || ')';
    END IF;
  END;

  -- Colonnes EMAIL / TELEPHONE de CLIENT : visibles seulement pour son site
  FUNCTION MASQUE_CLIENT (p_schema IN VARCHAR2, p_objet IN VARCHAR2) RETURN VARCHAR2 IS
  BEGIN
    IF SYS_CONTEXT('USERENV', 'SESSION_USER') = 'COOP' THEN
      RETURN NULL;
    ELSIF SITE_UTILISATEUR IS NULL THEN
      RETURN '1 = 0';
    ELSE
      RETURN 'ID_FERME = ' || SITE_UTILISATEUR;
    END IF;
  END;
END PKG_SECURITE;
/

-- Les politiques sont posées par 09c_politiques_system.sql (en SYSTEM).
