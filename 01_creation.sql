-- =====================================================================
-- 01_creation.sql  ·  L1 · Modèle  ·  Groupe 10 · Coopérative agricole
-- À exécuter connecté en COOP (coop / coop, service FREEPDB1).
-- Rejouable : supprime les tables existantes avant de les recréer.
-- =====================================================================
--
-- RÈGLES DE GESTION
-- RG1  La coopérative compte un siège (Paris) et des sites (Angers, Laval, Le Mans) ;
--      chaque site est rattaché à un siège, le siège n'est rattaché à personne.   (réflexive)
-- RG2  Un client est rattaché à un et un seul site ; un site a zéro ou plusieurs clients.
-- RG3  Un client peut ne pas avoir d'adresse électronique.
-- RG4  Deux fiches client désignent la même personne si leurs adresses électroniques
--      sont identiques après mise en minuscules et suppression des espaces.
-- RG5  Un panier appartient à une seule catégorie (fromage, fruits, légumes, mixte, viande).
-- RG6  Un panier est préparé par un seul site ; il a une date de début (retrait),
--      une durée, une capacité en places et un prix unitaire, tous strictement positifs.
-- RG7  Une commande est passée par un client, sur un panier, à une date donnée,
--      pour 1 à 3 places, avec un montant positif ou nul.                (association porteuse)
-- RG8  Le statut d'une commande est CONFIRMEE ou ANNULEE.
-- RG9  Une commande doit être passée au plus tard au début du panier.  (trigger, L4)
-- RG10 Le montant d'une commande vaut nb_places × prix unitaire du panier. (trigger, L4)
-- RG11 Le site d'une commande est celui de son panier.
-- RG12 Plusieurs commandes passées en une fois forment une commande groupée (id_groupe) ;
--      une commande appartient à zéro ou une commande groupée.
-- RG13 Une commande groupée est « tout ou rien » : toutes ses commandes sont acceptées,
--      ou aucune.                                                    (package, L4)
-- RG14 Les places confirmées d'un panier ne dépassent jamais sa capacité. (package, L4)
-- =====================================================================

BEGIN
  FOR t IN (SELECT table_name FROM user_tables
            WHERE table_name IN ('COMMANDE','GROUPE_COMMANDE','PANIER','CATEGORIE',
                                 'CLIENT','FERME')) LOOP
    EXECUTE IMMEDIATE 'DROP TABLE ' || t.table_name || ' CASCADE CONSTRAINTS PURGE';
  END LOOP;
END;
/

-- RG1 : siège et sites, association réflexive EST_RATTACHE_A
CREATE TABLE FERME (
    ID_FERME        NUMBER(3)       CONSTRAINT PK_FERME PRIMARY KEY,
    NOM             VARCHAR2(50)    CONSTRAINT NN_FERME_NOM NOT NULL,
    VILLE           VARCHAR2(50)    CONSTRAINT NN_FERME_VILLE NOT NULL,
    ROLE            VARCHAR2(10)    CONSTRAINT NN_FERME_ROLE NOT NULL,
    ID_SIEGE        NUMBER(3),
    CONSTRAINT CK_FERME_ROLE   CHECK (ROLE IN ('SIEGE','SITE')),
    CONSTRAINT FK_FERME_SIEGE  FOREIGN KEY (ID_SIEGE) REFERENCES FERME(ID_FERME),
    -- le siège n'a pas de siège, un site en a un
    CONSTRAINT CK_FERME_SIEGE  CHECK ((ROLE = 'SIEGE' AND ID_SIEGE IS NULL)
                                   OR (ROLE = 'SITE'  AND ID_SIEGE IS NOT NULL))
);

-- RG2, RG3, RG4
CREATE TABLE CLIENT (
    ID_CLIENT        NUMBER(8)      CONSTRAINT PK_CLIENT PRIMARY KEY,
    NOM              VARCHAR2(60)   CONSTRAINT NN_CLIENT_NOM NOT NULL,
    PRENOM           VARCHAR2(60)   CONSTRAINT NN_CLIENT_PRENOM NOT NULL,
    EMAIL            VARCHAR2(120),
    TELEPHONE        VARCHAR2(15),
    VILLE            VARCHAR2(50),
    ID_FERME         NUMBER(3)      CONSTRAINT NN_CLIENT_FERME NOT NULL,
    DATE_INSCRIPTION DATE           CONSTRAINT NN_CLIENT_DATE NOT NULL,
    -- RG4 : clé d'identification de la personne (colonne virtuelle, pas de stockage)
    EMAIL_NORM       VARCHAR2(120)
        GENERATED ALWAYS AS (CAST(LOWER(REPLACE(REPLACE(EMAIL, ' ', ''), CHR(9), '')) AS VARCHAR2(120))) VIRTUAL,
    CONSTRAINT FK_CLIENT_FERME FOREIGN KEY (ID_FERME) REFERENCES FERME(ID_FERME),
    CONSTRAINT CK_CLIENT_TEL   CHECK (TELEPHONE IS NULL OR REGEXP_LIKE(TELEPHONE, '^0[0-9]{9}$'))
);
-- Pas d'UNIQUE sur EMAIL_NORM : 65 fiches en double existent et portent des commandes ;
-- on les garde (on ne retire pas de données) et on les regroupe par EMAIL_NORM (C1).
CREATE INDEX IX_CLIENT_EMAIL_NORM ON CLIENT(EMAIL_NORM);
CREATE INDEX IX_CLIENT_FERME      ON CLIENT(ID_FERME);

-- RG5
CREATE TABLE CATEGORIE (
    CODE_CATEGORIE  VARCHAR2(20)    CONSTRAINT PK_CATEGORIE PRIMARY KEY
);

-- RG6
CREATE TABLE PANIER (
    ID_PANIER       NUMBER(8)       CONSTRAINT PK_PANIER PRIMARY KEY,
    LIBELLE         VARCHAR2(100)   CONSTRAINT NN_PANIER_LIBELLE NOT NULL,
    CODE_CATEGORIE  VARCHAR2(20)    CONSTRAINT NN_PANIER_CATEG NOT NULL,
    ID_FERME        NUMBER(3)       CONSTRAINT NN_PANIER_FERME NOT NULL,
    DEBUT           DATE            CONSTRAINT NN_PANIER_DEBUT NOT NULL,
    DUREE_MINUTES   NUMBER(4)       CONSTRAINT NN_PANIER_DUREE NOT NULL,
    CAPACITE        NUMBER(4)       CONSTRAINT NN_PANIER_CAPA NOT NULL,
    PRIX_UNITAIRE   NUMBER(8,2)     CONSTRAINT NN_PANIER_PRIX NOT NULL,
    CONSTRAINT UQ_PANIER_LIBELLE UNIQUE (LIBELLE),
    CONSTRAINT FK_PANIER_CATEG   FOREIGN KEY (CODE_CATEGORIE) REFERENCES CATEGORIE(CODE_CATEGORIE),
    CONSTRAINT FK_PANIER_FERME   FOREIGN KEY (ID_FERME) REFERENCES FERME(ID_FERME),
    CONSTRAINT CK_PANIER_DUREE   CHECK (DUREE_MINUTES > 0),
    CONSTRAINT CK_PANIER_CAPA    CHECK (CAPACITE > 0),
    CONSTRAINT CK_PANIER_PRIX    CHECK (PRIX_UNITAIRE > 0)
);
CREATE INDEX IX_PANIER_FERME ON PANIER(ID_FERME);
CREATE INDEX IX_PANIER_CATEG ON PANIER(CODE_CATEGORIE);

-- RG12
CREATE TABLE GROUPE_COMMANDE (
    ID_GROUPE       VARCHAR2(10)    CONSTRAINT PK_GROUPE PRIMARY KEY,
    DATE_CREATION   DATE            DEFAULT SYSDATE
);

-- RG7, RG8, RG12 : association porteuse entre CLIENT et PANIER
CREATE TABLE COMMANDE (
    ID_COMMANDE     NUMBER(10)      CONSTRAINT PK_COMMANDE PRIMARY KEY,
    ID_CLIENT       NUMBER(8)       CONSTRAINT NN_CMD_CLIENT NOT NULL,
    ID_PANIER       NUMBER(8)       CONSTRAINT NN_CMD_PANIER NOT NULL,
    DATE_COMMANDE   DATE            CONSTRAINT NN_CMD_DATE NOT NULL,
    NB_PLACES       NUMBER(2)       CONSTRAINT NN_CMD_PLACES NOT NULL,
    MONTANT         NUMBER(10,2)    CONSTRAINT NN_CMD_MONTANT NOT NULL,
    STATUT          VARCHAR2(10)    CONSTRAINT NN_CMD_STATUT NOT NULL,
    ID_GROUPE       VARCHAR2(10),
    CONSTRAINT FK_CMD_CLIENT  FOREIGN KEY (ID_CLIENT) REFERENCES CLIENT(ID_CLIENT),
    CONSTRAINT FK_CMD_PANIER  FOREIGN KEY (ID_PANIER) REFERENCES PANIER(ID_PANIER),
    CONSTRAINT FK_CMD_GROUPE  FOREIGN KEY (ID_GROUPE) REFERENCES GROUPE_COMMANDE(ID_GROUPE),
    CONSTRAINT CK_CMD_PLACES  CHECK (NB_PLACES BETWEEN 1 AND 3),
    CONSTRAINT CK_CMD_MONTANT CHECK (MONTANT >= 0),
    CONSTRAINT CK_CMD_STATUT  CHECK (STATUT IN ('CONFIRMEE','ANNULEE'))
);
CREATE INDEX IX_CMD_CLIENT ON COMMANDE(ID_CLIENT);
CREATE INDEX IX_CMD_PANIER ON COMMANDE(ID_PANIER);
CREATE INDEX IX_CMD_GROUPE ON COMMANDE(ID_GROUPE);

-- Les données (y compris FERME et CATEGORIE) sont chargées par 02_chargement.sql.

-- Vérification : liste des contraintes nommées
SELECT table_name, constraint_name, constraint_type
FROM   user_constraints
WHERE  table_name IN ('FERME','CLIENT','CATEGORIE','PANIER','GROUPE_COMMANDE','COMMANDE')
ORDER  BY table_name, constraint_type, constraint_name;
