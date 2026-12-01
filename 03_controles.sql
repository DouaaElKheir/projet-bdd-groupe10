-- =====================================================================
-- 03_controles.sql  ·  Valeurs de contrôle C1 à C9  ·  Groupe 10
-- À exécuter connecté en COOP, après 02_chargement.sql.
-- Une opération VALIDE = une ligne de COMMANDE (les non valides sont dans
-- REJET_COMMANDE). Le site d'une commande est celui de son panier.
-- Pour la capture : exécuter chaque requête seule (Ctrl+Entrée).
-- =====================================================================

-- C1 · nombre de personnes distinctes
-- (même email après minuscules et suppression des espaces ; sans email = une personne)
SELECT COUNT(DISTINCT NVL(EMAIL_NORM, 'SANS_EMAIL#' || ID_CLIENT)) AS C1_PERSONNES
FROM   CLIENT;

-- C2 · opérations non valides, total et répartition par motif
SELECT NVL(MOTIF, 'TOTAL') AS MOTIF_REJET, COUNT(*) AS C2_NB
FROM   REJET_COMMANDE
GROUP  BY ROLLUP (MOTIF)
ORDER  BY GROUPING(MOTIF), MOTIF_REJET;

-- C3 · opérations valides confirmées
SELECT COUNT(*) AS C3_VALIDES_CONFIRMEES
FROM   COMMANDE
WHERE  STATUT = 'CONFIRMEE';

-- C4 · jour où le plus d'opérations valides ont été passées (tous statuts)
SELECT TRUNC(DATE_COMMANDE) AS C4_JOUR, COUNT(*) AS C4_NB
FROM   COMMANDE
GROUP  BY TRUNC(DATE_COMMANDE)
ORDER  BY C4_NB DESC
FETCH FIRST 1 ROWS WITH TIES;

-- C5 · chiffre d'affaires de chaque site (valides confirmées)
SELECT f.VILLE AS SITE, SUM(c.MONTANT) AS C5_CA
FROM   COMMANDE c
JOIN   PANIER p ON p.ID_PANIER = c.ID_PANIER
JOIN   FERME  f ON f.ID_FERME  = p.ID_FERME
WHERE  c.STATUT = 'CONFIRMEE'
GROUP  BY f.VILLE
ORDER  BY f.VILLE;

-- C6 · personnes ayant des opérations valides sur au moins deux sites
SELECT COUNT(*) AS C6_PERSONNES_MULTI_SITES
FROM  (SELECT NVL(cl.EMAIL_NORM, 'SANS_EMAIL#' || cl.ID_CLIENT) AS PERSONNE
       FROM   COMMANDE c
       JOIN   CLIENT cl ON cl.ID_CLIENT = c.ID_CLIENT
       JOIN   PANIER p  ON p.ID_PANIER  = c.ID_PANIER
       GROUP  BY NVL(cl.EMAIL_NORM, 'SANS_EMAIL#' || cl.ID_CLIENT)
       HAVING COUNT(DISTINCT p.ID_FERME) >= 2);

-- C7 · paniers en sur-réservation (places valides confirmées > capacité)
SELECT COUNT(*) AS C7_PANIERS_SURRESERVES
FROM  (SELECT p.ID_PANIER
       FROM   COMMANDE c
       JOIN   PANIER p ON p.ID_PANIER = c.ID_PANIER
       WHERE  c.STATUT = 'CONFIRMEE'
       GROUP  BY p.ID_PANIER, p.CAPACITE
       HAVING SUM(c.NB_PLACES) > p.CAPACITE);

-- C8 · opérations groupées dont les opérations valides engagent au moins deux sites
SELECT COUNT(*) AS C8_GROUPES_MULTI_SITES
FROM  (SELECT c.ID_GROUPE
       FROM   COMMANDE c
       JOIN   PANIER p ON p.ID_PANIER = c.ID_PANIER
       WHERE  c.ID_GROUPE IS NOT NULL
       GROUP  BY c.ID_GROUPE
       HAVING COUNT(DISTINCT p.ID_FERME) >= 2);

-- C9 · places confirmées par catégorie (opérations valides confirmées)
SELECT p.CODE_CATEGORIE AS CATEGORIE, SUM(c.NB_PLACES) AS C9_PLACES
FROM   COMMANDE c
JOIN   PANIER p ON p.ID_PANIER = c.ID_PANIER
WHERE  c.STATUT = 'CONFIRMEE'
GROUP  BY p.CODE_CATEGORIE
ORDER  BY p.CODE_CATEGORIE;
