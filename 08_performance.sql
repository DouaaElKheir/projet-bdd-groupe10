-- =====================================================================
-- 08_performance.sql  ·  L5 · Performance  ·  Groupe 10
-- À exécuter connecté en COOP, après 05_fiabilite.sql.
-- Trois requêtes lentes sur notre volume, plan AVANT / APRÈS optimisation,
-- avec les blocs lus mesurés (colonne Buffers de DBMS_XPLAN, mode ALLSTATS LAST).
-- Le script supprime d'abord les optimisations pour que l'« avant » soit rejouable.
-- =====================================================================
SET PAGESIZE 200
SET LINESIZE 220

BEGIN
  FOR o IN (SELECT object_name, object_type FROM user_objects
            WHERE  object_name IN ('IX_CMD_DATE_STATUT_MONTANT','IX_CMD_PANIER_STATUT_PLACES')
               OR (object_name = 'MV_CA_MOIS_SITE' AND object_type = 'MATERIALIZED VIEW')) LOOP
    IF o.object_type = 'INDEX' THEN
      EXECUTE IMMEDIATE 'DROP INDEX ' || o.object_name;
    ELSE
      EXECUTE IMMEDIATE 'DROP MATERIALIZED VIEW ' || o.object_name;
    END IF;
  END LOOP;
END;
/

-- Volume des tables (blocs occupés)
SELECT table_name, num_rows, blocks FROM user_tables
WHERE  table_name IN ('COMMANDE','PANIER','CLIENT') ORDER BY table_name;

-- =====================================================================
-- Q1 · Tableau de bord du jour du pic : nombre de commandes et CA par statut
--      pour le 05/12/2026 (4 405 commandes sur 369 745).
-- =====================================================================
-- AVANT : aucun index sur DATE_COMMANDE -> lecture complète de COMMANDE
SELECT /*+ GATHER_PLAN_STATISTICS */ /* G10_Q1_AVANT */
       STATUT, COUNT(*) AS NB, SUM(MONTANT) AS CA
FROM   COMMANDE
WHERE  DATE_COMMANDE >= DATE '2026-12-05' AND DATE_COMMANDE < DATE '2026-12-06'
GROUP  BY STATUT;

SELECT t.PLAN_TABLE_OUTPUT
FROM  (SELECT sql_id, child_number FROM v$sql
       WHERE  sql_text LIKE '%G10_Q1_AVANT%' AND sql_text NOT LIKE '%v$sql%'
       ORDER  BY last_active_time DESC FETCH FIRST 1 ROWS ONLY) s,
       TABLE(DBMS_XPLAN.DISPLAY_CURSOR(s.sql_id, s.child_number, 'ALLSTATS LAST')) t;

-- OPTIMISATION : index couvrant (date, statut, montant) : la requête ne lit plus la table
CREATE INDEX IX_CMD_DATE_STATUT_MONTANT ON COMMANDE (DATE_COMMANDE, STATUT, MONTANT);

-- APRÈS
SELECT /*+ GATHER_PLAN_STATISTICS */ /* G10_Q1_APRES */
       STATUT, COUNT(*) AS NB, SUM(MONTANT) AS CA
FROM   COMMANDE
WHERE  DATE_COMMANDE >= DATE '2026-12-05' AND DATE_COMMANDE < DATE '2026-12-06'
GROUP  BY STATUT;

SELECT t.PLAN_TABLE_OUTPUT
FROM  (SELECT sql_id, child_number FROM v$sql
       WHERE  sql_text LIKE '%G10_Q1_APRES%' AND sql_text NOT LIKE '%v$sql%'
       ORDER  BY last_active_time DESC FETCH FIRST 1 ROWS ONLY) s,
       TABLE(DBMS_XPLAN.DISPLAY_CURSOR(s.sql_id, s.child_number, 'ALLSTATS LAST')) t;

-- =====================================================================
-- Q2 · Chiffre d'affaires confirmé par mois, par site et par catégorie
--      (tableau de bord du siège, consulté chaque jour).
-- =====================================================================
-- AVANT : jointure COMMANDE x PANIER x FERME et agrégation de 340 714 lignes
SELECT /*+ GATHER_PLAN_STATISTICS */ /* G10_Q2_AVANT */
       TRUNC(c.DATE_COMMANDE, 'MM') AS MOIS, f.VILLE AS SITE, p.CODE_CATEGORIE AS CATEGORIE,
       COUNT(*) AS NB_COMMANDES, SUM(c.MONTANT) AS CA
FROM   COMMANDE c
JOIN   PANIER p ON p.ID_PANIER = c.ID_PANIER
JOIN   FERME  f ON f.ID_FERME  = p.ID_FERME
WHERE  c.STATUT = 'CONFIRMEE'
AND    c.DATE_COMMANDE >= DATE '2026-10-01' AND c.DATE_COMMANDE < DATE '2027-01-01'
GROUP  BY TRUNC(c.DATE_COMMANDE, 'MM'), f.VILLE, p.CODE_CATEGORIE
ORDER  BY MOIS, SITE, CATEGORIE;

SELECT t.PLAN_TABLE_OUTPUT
FROM  (SELECT sql_id, child_number FROM v$sql
       WHERE  sql_text LIKE '%G10_Q2_AVANT%' AND sql_text NOT LIKE '%v$sql%'
       ORDER  BY last_active_time DESC FETCH FIRST 1 ROWS ONLY) s,
       TABLE(DBMS_XPLAN.DISPLAY_CURSOR(s.sql_id, s.child_number, 'ALLSTATS LAST')) t;

-- OPTIMISATION : vue matérialisée pré-agrégée, rafraîchie à la demande (chaque nuit).
-- Pas de rafraîchissement ON COMMIT : il ralentirait chaque commande le jour du pic.
CREATE MATERIALIZED VIEW MV_CA_MOIS_SITE
BUILD IMMEDIATE
REFRESH COMPLETE ON DEMAND
AS
SELECT TRUNC(c.DATE_COMMANDE, 'MM') AS MOIS, f.VILLE AS SITE, p.CODE_CATEGORIE AS CATEGORIE,
       COUNT(*) AS NB_COMMANDES, SUM(c.MONTANT) AS CA
FROM   COMMANDE c
JOIN   PANIER p ON p.ID_PANIER = c.ID_PANIER
JOIN   FERME  f ON f.ID_FERME  = p.ID_FERME
WHERE  c.STATUT = 'CONFIRMEE'
GROUP  BY TRUNC(c.DATE_COMMANDE, 'MM'), f.VILLE, p.CODE_CATEGORIE;

BEGIN
  DBMS_STATS.GATHER_TABLE_STATS(USER, 'MV_CA_MOIS_SITE');
END;
/

-- APRÈS : même résultat, lu dans la vue matérialisée
SELECT /*+ GATHER_PLAN_STATISTICS */ /* G10_Q2_APRES */
       MOIS, SITE, CATEGORIE, NB_COMMANDES, CA
FROM   MV_CA_MOIS_SITE
WHERE  MOIS >= DATE '2026-10-01' AND MOIS < DATE '2027-01-01'
ORDER  BY MOIS, SITE, CATEGORIE;

SELECT t.PLAN_TABLE_OUTPUT
FROM  (SELECT sql_id, child_number FROM v$sql
       WHERE  sql_text LIKE '%G10_Q2_APRES%' AND sql_text NOT LIKE '%v$sql%'
       ORDER  BY last_active_time DESC FETCH FIRST 1 ROWS ONLY) s,
       TABLE(DBMS_XPLAN.DISPLAY_CURSOR(s.sql_id, s.child_number, 'ALLSTATS LAST')) t;

-- Contrôle : la vue matérialisée donne bien le même total que C5
SELECT SITE, SUM(CA) AS CA_TOTAL FROM MV_CA_MOIS_SITE GROUP BY SITE ORDER BY SITE;

-- =====================================================================
-- Q3 · Places confirmées par panier et paniers en sur-réservation (C7),
--      requête de contrôle lancée avant chaque ouverture des ventes.
-- =====================================================================
-- AVANT : lecture complète de COMMANDE
SELECT /*+ GATHER_PLAN_STATISTICS */ /* G10_Q3_AVANT */
       COUNT(*) AS PANIERS_SURRESERVES
FROM  (SELECT c.ID_PANIER, SUM(c.NB_PLACES) AS PLACES
       FROM   COMMANDE c
       WHERE  c.STATUT = 'CONFIRMEE'
       GROUP  BY c.ID_PANIER) o
JOIN   PANIER p ON p.ID_PANIER = o.ID_PANIER
WHERE  o.PLACES > p.CAPACITE;

SELECT t.PLAN_TABLE_OUTPUT
FROM  (SELECT sql_id, child_number FROM v$sql
       WHERE  sql_text LIKE '%G10_Q3_AVANT%' AND sql_text NOT LIKE '%v$sql%'
       ORDER  BY last_active_time DESC FETCH FIRST 1 ROWS ONLY) s,
       TABLE(DBMS_XPLAN.DISPLAY_CURSOR(s.sql_id, s.child_number, 'ALLSTATS LAST')) t;

-- OPTIMISATION : index couvrant (panier, statut, places), plus étroit que la table :
-- Oracle le lit en entier (INDEX FAST FULL SCAN) au lieu de la table.
CREATE INDEX IX_CMD_PANIER_STATUT_PLACES ON COMMANDE (ID_PANIER, STATUT, NB_PLACES);

-- APRÈS
SELECT /*+ GATHER_PLAN_STATISTICS */ /* G10_Q3_APRES */
       COUNT(*) AS PANIERS_SURRESERVES
FROM  (SELECT c.ID_PANIER, SUM(c.NB_PLACES) AS PLACES
       FROM   COMMANDE c
       WHERE  c.STATUT = 'CONFIRMEE'
       GROUP  BY c.ID_PANIER) o
JOIN   PANIER p ON p.ID_PANIER = o.ID_PANIER
WHERE  o.PLACES > p.CAPACITE;

SELECT t.PLAN_TABLE_OUTPUT
FROM  (SELECT sql_id, child_number FROM v$sql
       WHERE  sql_text LIKE '%G10_Q3_APRES%' AND sql_text NOT LIKE '%v$sql%'
       ORDER  BY last_active_time DESC FETCH FIRST 1 ROWS ONLY) s,
       TABLE(DBMS_XPLAN.DISPLAY_CURSOR(s.sql_id, s.child_number, 'ALLSTATS LAST')) t;

-- APRÈS (bis) : avec la dénormalisation de L3, plus aucune agrégation
SELECT /*+ GATHER_PLAN_STATISTICS */ /* G10_Q3_DENORM */
       COUNT(*) AS PANIERS_SURRESERVES
FROM   PANIER
WHERE  PLACES_CONFIRMEES > CAPACITE;

SELECT t.PLAN_TABLE_OUTPUT
FROM  (SELECT sql_id, child_number FROM v$sql
       WHERE  sql_text LIKE '%G10_Q3_DENORM%' AND sql_text NOT LIKE '%v$sql%'
       ORDER  BY last_active_time DESC FETCH FIRST 1 ROWS ONLY) s,
       TABLE(DBMS_XPLAN.DISPLAY_CURSOR(s.sql_id, s.child_number, 'ALLSTATS LAST')) t;
