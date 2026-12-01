-- =====================================================================
-- 03b_requetes_metier.sql  ·  L2 · 10 requêtes métier  ·  Groupe 10
-- À exécuter connecté en COOP, après 02_chargement.sql (avant 04 ou après, au choix).
-- Opérations valides = table COMMANDE. Site d'une commande = site de son panier.
-- =====================================================================

-- R1 · JOINTURE EXTERNE
-- Énoncé : pour chaque site et chaque catégorie, combien de paniers n'ont jamais
-- eu une seule annulation ? (sert à repérer les produits « fiables »)
SELECT f.VILLE AS SITE, p.CODE_CATEGORIE AS CATEGORIE,
       COUNT(*)                                            AS NB_PANIERS,
       COUNT(CASE WHEN a.ID_PANIER IS NULL THEN 1 END)     AS PANIERS_SANS_ANNULATION
FROM   PANIER p
JOIN   FERME  f ON f.ID_FERME = p.ID_FERME
LEFT JOIN (SELECT DISTINCT ID_PANIER FROM COMMANDE WHERE STATUT = 'ANNULEE') a
       ON a.ID_PANIER = p.ID_PANIER
GROUP  BY f.VILLE, p.CODE_CATEGORIE
ORDER  BY f.VILLE, p.CODE_CATEGORIE;

-- R2 · HAVING
-- Énoncé : clients « fidèles » : au moins 25 commandes confirmées, avec leur
-- chiffre d'affaires ; les 10 plus gros.
SELECT c.ID_CLIENT, cl.NOM, cl.PRENOM,
       COUNT(*) AS NB_COMMANDES, SUM(c.MONTANT) AS CA_CLIENT
FROM   COMMANDE c
JOIN   CLIENT cl ON cl.ID_CLIENT = c.ID_CLIENT
WHERE  c.STATUT = 'CONFIRMEE'
GROUP  BY c.ID_CLIENT, cl.NOM, cl.PRENOM
HAVING COUNT(*) >= 25
ORDER  BY CA_CLIENT DESC
FETCH FIRST 10 ROWS ONLY;

-- R3 · SOUS-REQUÊTE CORRÉLÉE
-- Énoncé : combien de paniers sont vendus plus cher que la moyenne des paniers
-- de la même catégorie sur le même site ? (par site)
SELECT f.VILLE AS SITE, COUNT(*) AS PANIERS_AU_DESSUS_MOYENNE
FROM   PANIER p
JOIN   FERME  f ON f.ID_FERME = p.ID_FERME
WHERE  p.PRIX_UNITAIRE > (SELECT AVG(p2.PRIX_UNITAIRE)
                          FROM   PANIER p2
                          WHERE  p2.CODE_CATEGORIE = p.CODE_CATEGORIE
                          AND    p2.ID_FERME       = p.ID_FERME)
GROUP  BY f.VILLE
ORDER  BY f.VILLE;

-- R4 · DIVISION
-- Énoncé : combien de clients ont commandé (commande confirmée) dans TOUTES les
-- catégories de paniers ? « il n'existe pas de catégorie qu'ils n'aient pas commandée »
SELECT COUNT(*) AS CLIENTS_TOUTES_CATEGORIES
FROM   CLIENT cl
WHERE  NOT EXISTS (
         SELECT 1 FROM CATEGORIE k
         WHERE  NOT EXISTS (
                  SELECT 1 FROM COMMANDE c
                  JOIN   PANIER p ON p.ID_PANIER = c.ID_PANIER
                  WHERE  c.ID_CLIENT = cl.ID_CLIENT
                  AND    c.STATUT = 'CONFIRMEE'
                  AND    p.CODE_CATEGORIE = k.CODE_CATEGORIE));

-- R5 · FENÊTRAGE (rang)
-- Énoncé : les 3 paniers qui ont rapporté le plus sur chaque site.
SELECT SITE, RANG, ID_PANIER, LIBELLE, CA_PANIER
FROM  (SELECT f.VILLE AS SITE, p.ID_PANIER, p.LIBELLE, SUM(c.MONTANT) AS CA_PANIER,
              RANK() OVER (PARTITION BY f.VILLE ORDER BY SUM(c.MONTANT) DESC) AS RANG
       FROM   COMMANDE c
       JOIN   PANIER p ON p.ID_PANIER = c.ID_PANIER
       JOIN   FERME  f ON f.ID_FERME  = p.ID_FERME
       WHERE  c.STATUT = 'CONFIRMEE'
       GROUP  BY f.VILLE, p.ID_PANIER, p.LIBELLE)
WHERE  RANG <= 3
ORDER  BY SITE, RANG;

-- R6 · FENÊTRAGE (moyenne mobile)
-- Énoncé : le pic des fêtes : commandes valides par jour du 25/11 au 15/12/2026,
-- avec la moyenne mobile sur 7 jours et l'écart à cette moyenne.
SELECT JOUR, NB_COMMANDES,
       ROUND(AVG(NB_COMMANDES) OVER (ORDER BY JOUR ROWS BETWEEN 6 PRECEDING AND CURRENT ROW)) AS MOYENNE_7J,
       NB_COMMANDES - ROUND(AVG(NB_COMMANDES) OVER (ORDER BY JOUR ROWS BETWEEN 6 PRECEDING AND CURRENT ROW)) AS ECART
FROM  (SELECT TRUNC(DATE_COMMANDE) AS JOUR, COUNT(*) AS NB_COMMANDES
       FROM   COMMANDE
       WHERE  DATE_COMMANDE >= DATE '2026-11-19' AND DATE_COMMANDE < DATE '2026-12-16'
       GROUP  BY TRUNC(DATE_COMMANDE))
WHERE  JOUR >= DATE '2026-11-25'
ORDER  BY JOUR;

-- R7 · Taux de remplissage
-- Énoncé : taux de remplissage moyen des paniers (places confirmées / capacité),
-- par site et par catégorie.
SELECT f.VILLE AS SITE, p.CODE_CATEGORIE AS CATEGORIE,
       ROUND(100 * AVG(NVL(o.PLACES, 0) / p.CAPACITE), 1) AS TAUX_REMPLISSAGE_PCT
FROM   PANIER p
JOIN   FERME f ON f.ID_FERME = p.ID_FERME
LEFT JOIN (SELECT ID_PANIER, SUM(NB_PLACES) AS PLACES FROM COMMANDE
           WHERE STATUT = 'CONFIRMEE' GROUP BY ID_PANIER) o ON o.ID_PANIER = p.ID_PANIER
GROUP  BY f.VILLE, p.CODE_CATEGORIE
ORDER  BY f.VILLE, p.CODE_CATEGORIE;

-- R8 · Taux d'annulation
-- Énoncé : taux d'annulation des commandes valides par site.
SELECT f.VILLE AS SITE, COUNT(*) AS NB_COMMANDES,
       SUM(CASE WHEN c.STATUT = 'ANNULEE' THEN 1 ELSE 0 END) AS NB_ANNULEES,
       ROUND(100 * AVG(CASE WHEN c.STATUT = 'ANNULEE' THEN 1 ELSE 0 END), 2) AS TAUX_ANNULATION_PCT
FROM   COMMANDE c
JOIN   PANIER p ON p.ID_PANIER = c.ID_PANIER
JOIN   FERME  f ON f.ID_FERME  = p.ID_FERME
GROUP  BY f.VILLE
ORDER  BY f.VILLE;

-- R9 · Commandes groupées
-- Énoncé : répartition des commandes groupées selon le nombre de sites engagés
-- (opérations valides), avec leur panier moyen.
SELECT NB_SITES, COUNT(*) AS NB_GROUPES, ROUND(AVG(MONTANT_GROUPE), 2) AS MONTANT_MOYEN
FROM  (SELECT c.ID_GROUPE, COUNT(DISTINCT p.ID_FERME) AS NB_SITES, SUM(c.MONTANT) AS MONTANT_GROUPE
       FROM   COMMANDE c
       JOIN   PANIER p ON p.ID_PANIER = c.ID_PANIER
       WHERE  c.ID_GROUPE IS NOT NULL
       GROUP  BY c.ID_GROUPE)
GROUP  BY NB_SITES
ORDER  BY NB_SITES;

-- R10 · Anticipation des commandes
-- Énoncé : combien de jours avant le retrait les clients commandent-ils, par catégorie ?
-- (médiane et 90e centile, utiles pour dimensionner le pic)
SELECT p.CODE_CATEGORIE AS CATEGORIE,
       ROUND(MEDIAN(p.DEBUT - c.DATE_COMMANDE), 1)                                         AS MEDIANE_JOURS,
       ROUND(PERCENTILE_CONT(0.9) WITHIN GROUP (ORDER BY p.DEBUT - c.DATE_COMMANDE), 1)  AS P90_JOURS
FROM   COMMANDE c
JOIN   PANIER p ON p.ID_PANIER = c.ID_PANIER
GROUP  BY p.CODE_CATEGORIE
ORDER  BY p.CODE_CATEGORIE;
