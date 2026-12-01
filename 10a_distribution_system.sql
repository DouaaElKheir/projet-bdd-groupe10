-- =====================================================================
-- 10a_distribution_system.sql  ·  L6 · Distribution  ·  Groupe 10
-- À exécuter connecté en SYSTEM.
-- Un schéma par site (SITE_ANGERS, SITE_LAVAL, SITE_LEMANS) : chaque site est
-- une « base » autonome, reliée au siège (COOP) par un lien de base de données.
-- Fragmentation horizontale :
--   CLIENT   : par site de rattachement du client   (CHECK ID_FERME = site)
--   PANIER   : par site qui prépare le panier       (CHECK ID_FERME = site)
--   COMMANDE : fragmentation dérivée de PANIER (le site d'une commande est celui
--              de son panier) -> clé étrangère vers PANIER locale au site
--   FERME, CATEGORIE : petits référentiels, répliqués sur chaque site
-- Pas de clé étrangère COMMANDE -> CLIENT : 6,3 % des commandes viennent d'un
-- client d'un autre site (contrôle fait par le siège au passage de commande).
-- Mots de passe de TP : site / site.
-- =====================================================================
DECLARE
  TYPE t_sites IS TABLE OF NUMBER INDEX BY VARCHAR2(30);
  v_sites t_sites;
  s VARCHAR2(30);
  PROCEDURE ddl(p VARCHAR2) IS BEGIN EXECUTE IMMEDIATE p; END;
BEGIN
  v_sites('SITE_ANGERS') := 2;
  v_sites('SITE_LAVAL')  := 3;
  v_sites('SITE_LEMANS') := 4;
  s := v_sites.FIRST;
  WHILE s IS NOT NULL LOOP
    FOR u IN (SELECT username FROM dba_users WHERE username = s) LOOP
      FOR k IN (SELECT sid, serial# AS ser FROM v$session WHERE username = s) LOOP
        BEGIN
          ddl('ALTER SYSTEM KILL SESSION ''' || k.sid || ',' || k.ser || ''' IMMEDIATE');
        EXCEPTION WHEN OTHERS THEN
          IF SQLCODE != -31 THEN RAISE; END IF;   -- ORA-00031 : session marquée pour fermeture
        END;
      END LOOP;
      -- une session tuée met quelques secondes à disparaître (sinon ORA-01940)
      FOR essai IN 1 .. 30 LOOP
        BEGIN
          ddl('DROP USER ' || s || ' CASCADE');
          EXIT;
        EXCEPTION WHEN OTHERS THEN
          IF SQLCODE != -1940 OR essai = 30 THEN RAISE; END IF;
          DBMS_SESSION.SLEEP(1);
        END;
      END LOOP;
    END LOOP;
    ddl('CREATE USER ' || s || ' IDENTIFIED BY "site" DEFAULT TABLESPACE USERS QUOTA UNLIMITED ON USERS');
    ddl('GRANT CREATE SESSION TO ' || s);

    ddl('CREATE TABLE ' || s || '.FERME (
           ID_FERME NUMBER(3) CONSTRAINT PK_FERME PRIMARY KEY,
           NOM VARCHAR2(50) CONSTRAINT NN_FERME_NOM NOT NULL,
           VILLE VARCHAR2(50) CONSTRAINT NN_FERME_VILLE NOT NULL,
           ROLE VARCHAR2(10) CONSTRAINT NN_FERME_ROLE NOT NULL,
           ID_SIEGE NUMBER(3))');
    ddl('CREATE TABLE ' || s || '.CATEGORIE (
           CODE_CATEGORIE VARCHAR2(20) CONSTRAINT PK_CATEGORIE PRIMARY KEY)');
    ddl('CREATE TABLE ' || s || '.CLIENT (
           ID_CLIENT NUMBER(8) CONSTRAINT PK_CLIENT PRIMARY KEY,
           NOM VARCHAR2(60) CONSTRAINT NN_CLIENT_NOM NOT NULL,
           PRENOM VARCHAR2(60) CONSTRAINT NN_CLIENT_PRENOM NOT NULL,
           EMAIL VARCHAR2(120), TELEPHONE VARCHAR2(15), VILLE VARCHAR2(50),
           ID_FERME NUMBER(3) CONSTRAINT NN_CLIENT_FERME NOT NULL,
           DATE_INSCRIPTION DATE CONSTRAINT NN_CLIENT_DATE NOT NULL,
           CONSTRAINT FK_CLIENT_FERME FOREIGN KEY (ID_FERME) REFERENCES ' || s || '.FERME(ID_FERME),
           CONSTRAINT CK_CLIENT_FRAGMENT CHECK (ID_FERME = ' || v_sites(s) || '))');
    ddl('CREATE TABLE ' || s || '.PANIER (
           ID_PANIER NUMBER(8) CONSTRAINT PK_PANIER PRIMARY KEY,
           LIBELLE VARCHAR2(100) CONSTRAINT NN_PANIER_LIBELLE NOT NULL,
           CODE_CATEGORIE VARCHAR2(20) CONSTRAINT NN_PANIER_CATEG NOT NULL,
           ID_FERME NUMBER(3) CONSTRAINT NN_PANIER_FERME NOT NULL,
           DEBUT DATE CONSTRAINT NN_PANIER_DEBUT NOT NULL,
           DUREE_MINUTES NUMBER(4) CONSTRAINT NN_PANIER_DUREE NOT NULL,
           CAPACITE NUMBER(4) CONSTRAINT NN_PANIER_CAPA NOT NULL,
           PRIX_UNITAIRE NUMBER(8,2) CONSTRAINT NN_PANIER_PRIX NOT NULL,
           CONSTRAINT FK_PANIER_CATEG FOREIGN KEY (CODE_CATEGORIE) REFERENCES ' || s || '.CATEGORIE(CODE_CATEGORIE),
           CONSTRAINT FK_PANIER_FERME FOREIGN KEY (ID_FERME) REFERENCES ' || s || '.FERME(ID_FERME),
           CONSTRAINT CK_PANIER_FRAGMENT CHECK (ID_FERME = ' || v_sites(s) || '))');
    ddl('CREATE TABLE ' || s || '.COMMANDE (
           ID_COMMANDE NUMBER(10) CONSTRAINT PK_COMMANDE PRIMARY KEY,
           ID_CLIENT NUMBER(8) CONSTRAINT NN_CMD_CLIENT NOT NULL,
           ID_PANIER NUMBER(8) CONSTRAINT NN_CMD_PANIER NOT NULL,
           DATE_COMMANDE DATE CONSTRAINT NN_CMD_DATE NOT NULL,
           NB_PLACES NUMBER(2) CONSTRAINT NN_CMD_PLACES NOT NULL,
           MONTANT NUMBER(10,2) CONSTRAINT NN_CMD_MONTANT NOT NULL,
           STATUT VARCHAR2(10) CONSTRAINT NN_CMD_STATUT NOT NULL,
           ID_GROUPE VARCHAR2(10),
           CONSTRAINT FK_CMD_PANIER FOREIGN KEY (ID_PANIER) REFERENCES ' || s || '.PANIER(ID_PANIER),
           CONSTRAINT CK_CMD_PLACES CHECK (NB_PLACES BETWEEN 1 AND 3),
           CONSTRAINT CK_CMD_MONTANT CHECK (MONTANT >= 0),
           CONSTRAINT CK_CMD_STATUT CHECK (STATUT IN (''CONFIRMEE'',''ANNULEE'')))');
    ddl('CREATE INDEX ' || s || '.IX_CMD_PANIER ON ' || s || '.COMMANDE(ID_PANIER)');
    ddl('CREATE INDEX ' || s || '.IX_CMD_CLIENT ON ' || s || '.COMMANDE(ID_CLIENT)');
    s := v_sites.NEXT(s);
  END LOOP;
END;
/

SELECT owner, table_name FROM dba_tables
WHERE  owner IN ('SITE_ANGERS','SITE_LAVAL','SITE_LEMANS')
ORDER  BY owner, table_name;
