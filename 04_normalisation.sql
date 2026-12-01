-- =====================================================================
-- 04_normalisation.sql  ·  L3 · Normalisation  ·  Groupe 10
-- À exécuter connecté en COOP, après 02_chargement.sql.
-- 1. construit le fichier des opérations « à plat » (une ligne par commande
--    valide, avec son client, son panier et les sites) ;
-- 2. vérifie sur les données chaque dépendance fonctionnelle (DF) ;
-- 3. montre que la décomposition en 3NF/BCNF est sans perte ;
-- 4. met en place la dénormalisation assumée PANIER.PLACES_CONFIRMEES.
-- =====================================================================
--
-- Relation à plat R (clé : ID_COMMANDE)
--   ID_COMMANDE, DATE_COMMANDE, NB_PLACES, MONTANT, STATUT, ID_GROUPE,
--   ID_CLIENT, NOM, PRENOM, EMAIL, TELEPHONE, VILLE_CLIENT, ID_FERME_CLIENT, DATE_INSCRIPTION,
--   ID_PANIER, LIBELLE, CATEGORIE, ID_FERME_PANIER, VILLE_SITE, DEBUT, DUREE_MINUTES,
--   CAPACITE, PRIX_UNITAIRE
--
-- DF retenues (issues des règles de gestion, pas seulement des données) :
--   DF1 ID_COMMANDE -> DATE_COMMANDE, NB_PLACES, MONTANT, STATUT, ID_GROUPE, ID_CLIENT, ID_PANIER
--   DF2 ID_CLIENT   -> NOM, PRENOM, EMAIL, TELEPHONE, VILLE_CLIENT, ID_FERME_CLIENT, DATE_INSCRIPTION
--   DF3 ID_PANIER   -> LIBELLE, CATEGORIE, ID_FERME_PANIER, DEBUT, DUREE_MINUTES, CAPACITE, PRIX_UNITAIRE
--   DF4 LIBELLE     -> ID_PANIER            (libellé unique : LIBELLE est clé candidate de PANIER)
--   DF5 ID_FERME    -> NOM_FERME, VILLE_SITE
-- DF observées mais NON retenues :
--   N1 ID_PANIER, NB_PLACES -> MONTANT : vraie aujourd'hui, mais le montant est le prix
--      payé à la date de commande ; si le prix d'un panier change, elle tombe.
--      MONTANT reste donc un attribut historique de COMMANDE.
--   N2 VILLE_CLIENT -> ID_FERME_CLIENT : vraie dans nos données (chaque client vit dans
--      la ville de son site) mais aucune règle ne l'impose : un client de Laval peut
--      être rattaché au site du Mans.
-- DF attendues mais FAUSSES dans les données :
--   F1 EMAIL_NORM -> ID_CLIENT (doublons de fiches, défaut D4)
--   F2 ID_GROUPE  -> ID_CLIENT (9 groupes à plusieurs clients, défaut D6)
--
-- Formes normales de R : 1NF (valeurs atomiques), 2NF (clé à un seul attribut),
-- pas 3NF : ID_COMMANDE -> ID_CLIENT -> NOM… est transitive (de même via ID_PANIER
-- et ID_FERME). Décomposition selon DF2, DF3, DF5 :
--   FERME(ID_FERME, NOM, VILLE, ROLE, ID_SIEGE)
--   CLIENT(ID_CLIENT, NOM, PRENOM, EMAIL, TELEPHONE, VILLE, #ID_FERME, DATE_INSCRIPTION)
--   CATEGORIE(CODE_CATEGORIE)
--   PANIER(ID_PANIER, LIBELLE, #CODE_CATEGORIE, #ID_FERME, DEBUT, DUREE_MINUTES, CAPACITE, PRIX_UNITAIRE)
--   GROUPE_COMMANDE(ID_GROUPE, DATE_CREATION)
--   COMMANDE(ID_COMMANDE, #ID_CLIENT, #ID_PANIER, DATE_COMMANDE, NB_PLACES, MONTANT, STATUT, #ID_GROUPE)
-- Chaque déterminant est une clé (candidate) de sa table : le schéma est en BCNF.
-- =====================================================================

BEGIN
  FOR t IN (SELECT table_name FROM user_tables WHERE table_name = 'COMMANDE_A_PLAT') LOOP
    EXECUTE IMMEDIATE 'DROP TABLE COMMANDE_A_PLAT PURGE';
  END LOOP;
END;
/

-- ---------- 1. Fichier à plat ----------
CREATE TABLE COMMANDE_A_PLAT AS
SELECT c.ID_COMMANDE, c.DATE_COMMANDE, c.NB_PLACES, c.MONTANT, c.STATUT, c.ID_GROUPE,
       cl.ID_CLIENT, cl.NOM, cl.PRENOM, cl.EMAIL, cl.EMAIL_NORM, cl.TELEPHONE,
       cl.VILLE AS VILLE_CLIENT, cl.ID_FERME AS ID_FERME_CLIENT, cl.DATE_INSCRIPTION,
       p.ID_PANIER, p.LIBELLE, p.CODE_CATEGORIE AS CATEGORIE, p.ID_FERME AS ID_FERME_PANIER,
       fp.NOM AS NOM_FERME, fp.VILLE AS VILLE_SITE,
       p.DEBUT, p.DUREE_MINUTES, p.CAPACITE, p.PRIX_UNITAIRE
FROM   COMMANDE c
JOIN   CLIENT cl ON cl.ID_CLIENT = c.ID_CLIENT
JOIN   PANIER p  ON p.ID_PANIER  = c.ID_PANIER
JOIN   FERME  fp ON fp.ID_FERME  = p.ID_FERME;

SELECT COUNT(*) AS NB_LIGNES_A_PLAT, COUNT(DISTINCT ID_COMMANDE) AS NB_COMMANDES
FROM   COMMANDE_A_PLAT;

-- ---------- 2. Vérification des DF sur les données ----------
-- Pour X -> Y : nombre de valeurs de X associées à plus d'une valeur de Y.
-- 0 = la DF est respectée par les données.
SELECT 'DF2 ID_CLIENT -> attributs client' AS DEPENDANCE, COUNT(*) AS NB_VIOLATIONS FROM (
  SELECT ID_CLIENT FROM COMMANDE_A_PLAT GROUP BY ID_CLIENT
  HAVING COUNT(DISTINCT NOM||'|'||PRENOM||'|'||EMAIL||'|'||TELEPHONE||'|'||VILLE_CLIENT||'|'
                        ||ID_FERME_CLIENT||'|'||TO_CHAR(DATE_INSCRIPTION,'YYYY-MM-DD')) > 1)
UNION ALL
SELECT 'DF3 ID_PANIER -> attributs panier', COUNT(*) FROM (
  SELECT ID_PANIER FROM COMMANDE_A_PLAT GROUP BY ID_PANIER
  HAVING COUNT(DISTINCT LIBELLE||'|'||CATEGORIE||'|'||ID_FERME_PANIER||'|'||TO_CHAR(DEBUT,'YYYY-MM-DD HH24:MI')
                        ||'|'||DUREE_MINUTES||'|'||CAPACITE||'|'||PRIX_UNITAIRE) > 1)
UNION ALL
SELECT 'DF4 LIBELLE -> ID_PANIER', COUNT(*) FROM (
  SELECT LIBELLE FROM COMMANDE_A_PLAT GROUP BY LIBELLE HAVING COUNT(DISTINCT ID_PANIER) > 1)
UNION ALL
SELECT 'DF5 ID_FERME_PANIER -> NOM_FERME, VILLE_SITE', COUNT(*) FROM (
  SELECT ID_FERME_PANIER FROM COMMANDE_A_PLAT GROUP BY ID_FERME_PANIER
  HAVING COUNT(DISTINCT NOM_FERME||'|'||VILLE_SITE) > 1)
UNION ALL
SELECT 'N1 ID_PANIER, NB_PLACES -> MONTANT (non retenue)', COUNT(*) FROM (
  SELECT ID_PANIER, NB_PLACES FROM COMMANDE_A_PLAT GROUP BY ID_PANIER, NB_PLACES
  HAVING COUNT(DISTINCT MONTANT) > 1)
UNION ALL
SELECT 'N2 VILLE_CLIENT -> ID_FERME_CLIENT (non retenue)', COUNT(*) FROM (
  SELECT VILLE_CLIENT FROM COMMANDE_A_PLAT GROUP BY VILLE_CLIENT
  HAVING COUNT(DISTINCT ID_FERME_CLIENT) > 1)
UNION ALL
SELECT 'F1 EMAIL_NORM -> ID_CLIENT (fausse)', COUNT(*) FROM (
  SELECT EMAIL_NORM FROM COMMANDE_A_PLAT WHERE EMAIL_NORM IS NOT NULL GROUP BY EMAIL_NORM
  HAVING COUNT(DISTINCT ID_CLIENT) > 1)
UNION ALL
SELECT 'F2 ID_GROUPE -> ID_CLIENT (fausse)', COUNT(*) FROM (
  SELECT ID_GROUPE FROM COMMANDE_A_PLAT WHERE ID_GROUPE IS NOT NULL GROUP BY ID_GROUPE
  HAVING COUNT(DISTINCT ID_CLIENT) > 1);

-- ---------- 3. Décomposition sans perte ----------
-- On projette R sur les relations de la décomposition, on les rejoint, et on
-- compare au fichier à plat : 0 ligne en trop, 0 ligne perdue.
WITH
  R_CLIENT   AS (SELECT DISTINCT ID_CLIENT, NOM, PRENOM, EMAIL, TELEPHONE, VILLE_CLIENT,
                                 ID_FERME_CLIENT, DATE_INSCRIPTION FROM COMMANDE_A_PLAT),
  R_PANIER   AS (SELECT DISTINCT ID_PANIER, LIBELLE, CATEGORIE, ID_FERME_PANIER, DEBUT,
                                 DUREE_MINUTES, CAPACITE, PRIX_UNITAIRE FROM COMMANDE_A_PLAT),
  R_FERME    AS (SELECT DISTINCT ID_FERME_PANIER, NOM_FERME, VILLE_SITE FROM COMMANDE_A_PLAT),
  R_COMMANDE AS (SELECT ID_COMMANDE, DATE_COMMANDE, NB_PLACES, MONTANT, STATUT, ID_GROUPE,
                        ID_CLIENT, ID_PANIER FROM COMMANDE_A_PLAT),
  REJOINT AS (
    SELECT c.ID_COMMANDE, c.DATE_COMMANDE, c.NB_PLACES, c.MONTANT, c.STATUT, c.ID_GROUPE,
           cl.ID_CLIENT, cl.NOM, cl.PRENOM, cl.EMAIL, cl.TELEPHONE, cl.VILLE_CLIENT,
           cl.ID_FERME_CLIENT, cl.DATE_INSCRIPTION,
           p.ID_PANIER, p.LIBELLE, p.CATEGORIE, p.ID_FERME_PANIER, f.NOM_FERME, f.VILLE_SITE,
           p.DEBUT, p.DUREE_MINUTES, p.CAPACITE, p.PRIX_UNITAIRE
    FROM R_COMMANDE c
    JOIN R_CLIENT cl ON cl.ID_CLIENT = c.ID_CLIENT
    JOIN R_PANIER p  ON p.ID_PANIER  = c.ID_PANIER
    JOIN R_FERME  f  ON f.ID_FERME_PANIER = p.ID_FERME_PANIER),
  ORIGINE AS (
    SELECT ID_COMMANDE, DATE_COMMANDE, NB_PLACES, MONTANT, STATUT, ID_GROUPE,
           ID_CLIENT, NOM, PRENOM, EMAIL, TELEPHONE, VILLE_CLIENT, ID_FERME_CLIENT, DATE_INSCRIPTION,
           ID_PANIER, LIBELLE, CATEGORIE, ID_FERME_PANIER, NOM_FERME, VILLE_SITE,
           DEBUT, DUREE_MINUTES, CAPACITE, PRIX_UNITAIRE
    FROM COMMANDE_A_PLAT)
SELECT (SELECT COUNT(*) FROM ORIGINE) AS LIGNES_A_PLAT,
       (SELECT COUNT(*) FROM REJOINT) AS LIGNES_REJOINTES,
       (SELECT COUNT(*) FROM (SELECT * FROM REJOINT MINUS SELECT * FROM ORIGINE)) AS LIGNES_EN_TROP,
       (SELECT COUNT(*) FROM (SELECT * FROM ORIGINE MINUS SELECT * FROM REJOINT)) AS LIGNES_PERDUES
FROM DUAL;

-- ---------- 4. Dénormalisation assumée : PANIER.PLACES_CONFIRMEES ----------
-- Redondance : PLACES_CONFIRMEES = SUM(NB_PLACES) des commandes confirmées du panier.
-- Pourquoi : la vérification « reste-t-il des places ? » est faite à chaque commande,
-- et des milliers de fois le jour du pic (05/12/2026 : 4 405 commandes). Lire une
-- colonne du panier verrouillé (SELECT … FOR UPDATE, L4) évite d'agréger COMMANDE
-- à chaque fois et sert aussi de point de verrouillage contre la sur-réservation.
-- Coût : la colonne doit rester juste -> maintenue par le trigger TRG_COMMANDE_PLACES (L4),
-- et contrôlée par la requête de cohérence ci-dessous.
DECLARE
  n NUMBER;
BEGIN
  SELECT COUNT(*) INTO n FROM user_tab_columns
  WHERE  table_name = 'PANIER' AND column_name = 'PLACES_CONFIRMEES';
  IF n = 0 THEN
    EXECUTE IMMEDIATE 'ALTER TABLE PANIER ADD (PLACES_CONFIRMEES NUMBER(5) DEFAULT 0 '
                   || 'CONSTRAINT NN_PANIER_PLACES_CONF NOT NULL '
                   || 'CONSTRAINT CK_PANIER_PLACES_CONF CHECK (PLACES_CONFIRMEES >= 0))';
  END IF;
END;
/

UPDATE PANIER p
SET    PLACES_CONFIRMEES = (SELECT NVL(SUM(c.NB_PLACES), 0)
                            FROM   COMMANDE c
                            WHERE  c.ID_PANIER = p.ID_PANIER AND c.STATUT = 'CONFIRMEE');
COMMIT;

-- Contrôle de cohérence de la redondance (doit renvoyer 0)
SELECT COUNT(*) AS PANIERS_INCOHERENTS
FROM   PANIER p
WHERE  p.PLACES_CONFIRMEES <> (SELECT NVL(SUM(c.NB_PLACES), 0) FROM COMMANDE c
                               WHERE c.ID_PANIER = p.ID_PANIER AND c.STATUT = 'CONFIRMEE');

-- Les 31 paniers déjà en sur-réservation (C7) restent visibles
SELECT COUNT(*) AS PANIERS_SURRESERVES FROM PANIER WHERE PLACES_CONFIRMEES > CAPACITE;
