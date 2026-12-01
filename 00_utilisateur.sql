-- =====================================================================
-- 00_utilisateur.sql  ·  Groupe 10 · Coopérative agricole
-- À exécuter UNE FOIS, connecté en SYSTEM (system / oracle, service FREEPDB1).
-- Crée le compte COOP (propriétaire du schéma du projet) et le répertoire
-- Oracle qui pointe sur les CSV : bdd-kit/1-oracle-mysql/scripts/groupe10/donnees
-- (monté dans le conteneur sous /scripts/groupe10/donnees).
-- =====================================================================

-- Rejouable : supprime le compte s'il existe déjà
BEGIN
  -- coupe les sessions encore ouvertes par COOP (sinon ORA-01940)
  FOR k IN (SELECT sid, serial# AS ser FROM v$session WHERE username = 'COOP') LOOP
    BEGIN
      EXECUTE IMMEDIATE 'ALTER SYSTEM KILL SESSION ''' || k.sid || ',' || k.ser || ''' IMMEDIATE';
    EXCEPTION WHEN OTHERS THEN
      IF SQLCODE != -31 THEN RAISE; END IF;
    END;
  END LOOP;
  EXECUTE IMMEDIATE 'DROP USER coop CASCADE';
EXCEPTION WHEN OTHERS THEN
  IF SQLCODE != -1918 THEN RAISE; END IF;   -- ORA-01918 : l'utilisateur n'existe pas
END;
/

-- Les rôles du L5 survivent au DROP USER (ils appartiennent à la base, pas au
-- schéma) : COOP ne pourrait pas les recréer -> on les supprime ici, en SYSTEM.
BEGIN
  FOR r IN (SELECT role FROM dba_roles WHERE role IN ('ROLE_ANALYSTE','ROLE_AGENT_SITE')) LOOP
    EXECUTE IMMEDIATE 'DROP ROLE ' || r.role;
  END LOOP;
END;
/

CREATE USER coop IDENTIFIED BY "coop"
    DEFAULT TABLESPACE USERS
    QUOTA UNLIMITED ON USERS;

GRANT CREATE SESSION, CREATE TABLE, CREATE VIEW, CREATE SEQUENCE, CREATE PROCEDURE,
      CREATE TRIGGER, CREATE TYPE, CREATE SYNONYM, CREATE MATERIALIZED VIEW,
      CREATE DATABASE LINK, CREATE ROLE TO coop;

-- Lecture du dictionnaire (plans d'exécution, statistiques) : utile pour L5
GRANT SELECT_CATALOG_ROLE TO coop;

-- Accès aux CSV du groupe (tables externes, L2)
CREATE OR REPLACE DIRECTORY DIR_GROUPE10 AS '/scripts/groupe10/donnees';
GRANT READ ON DIRECTORY DIR_GROUPE10 TO coop;

SELECT username, created FROM dba_users WHERE username = 'COOP';
