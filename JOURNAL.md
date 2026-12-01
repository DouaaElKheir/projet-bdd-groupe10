# Journal de bord — Groupe 10 · Coopérative agricole

## 30/11/2026

**Analyse des données.** 20 537 clients, 22 857 paniers, 370 099 commandes. Défauts trouvés : 260 commandes sur panier inexistant, 30 montants négatifs, 64 commandes passées après le début du panier, 65 fiches clients en double (email identique après minuscules et suppression des espaces), 34 clients sans email, 9 commandes groupées mêlant plusieurs clients.
Décision : rejet tracé des commandes non valides dans `REJET_COMMANDE` (motif + date) ; clients en double conservés et regroupés par la colonne virtuelle `EMAIL_NORM`.

**Installation.** Le conteneur `oracle-bdd` s'arrêtait au démarrage.
Erreur : `ORA-01092: ORACLE instance terminated. Disconnection forced`, et `docker inspect` → `OOMKilled true`.
Cause : 3,7 Go de RAM pour Docker, déjà occupés par d'autres projets. Résolution : arrêt des autres conteneurs. Le conteneur existant n'avait pas le dossier `/scripts` monté : renommé `oracle-bdd-ancien`, Oracle recréé avec `docker compose up -d oracle` (kit du cours).

**01_creation.sql** — 2 erreurs sur la colonne virtuelle `EMAIL_NORM` :
1. `ORA-12899: valeur trop grande pour la colonne "EMAIL_NORM" (réelle : 4000, maximum : 120)` : REGEXP_REPLACE renvoie un VARCHAR2(4000). Correction : `CAST(... AS VARCHAR2(120))`.
2. `ORA-54002: seules les fonctions pures peuvent être indiquées dans une expression de colonne virtuelle` : REGEXP_REPLACE avec `[[:space:]]` dépend des paramètres NLS. Vérification sur les données : les seuls blancs dans les emails sont des espaces. Correction : `LOWER(REPLACE(REPLACE(EMAIL, ' ', ''), CHR(9), ''))`.
Résultat : 6 tables, 43 contraintes nommées.

**02_chargement.sql** — chargement par tables externes (DIR_GROUPE10) en 37 s, sans erreur : 369 745 commandes valides, 354 rejets, 2 515 commandes groupées.

**03_controles.sql** — C2 : `ORA-00979` (l'alias `MOTIF` masquait la colonne dans l'ORDER BY). Correction : alias renommé `MOTIF_REJET`.
Valeurs obtenues : C1 20 472 · C2 354 (64 / 30 / 260) · C3 340 714 · C4 05/12/2026, 4 405 · C5 Angers 9 231 000, Laval 4 415 718, Le Mans 6 391 489 · C6 12 426 · C7 31 · C8 1 770 · C9 fromage 136 050, fruits 131 966, légumes 133 755, mixte 132 409, viande 133 507.

**Usage de l'IA (à reporter dans la déclaration).** Scripts 00 à 03 rédigés avec Claude. Erreurs de l'IA détectées à l'exécution : ORA-12899 et ORA-54002 (colonne virtuelle), ORA-00979 (alias). Choix d'interprétation à valider par le groupe : C4 et C6 comptent les commandes valides de tout statut (le sujet ne parle pas du statut).

**04_normalisation.sql (L3)** — exécuté sans erreur en 27 s. Fichier à plat : 369 745 lignes. DF2 à DF5 respectées (0 violation) ; N1 et N2 vraies dans les données mais non retenues comme règles (prix historique ; ville du client ≠ site en général) ; F1 EMAIL_NORM → ID_CLIENT fausse (65), F2 ID_GROUPE → ID_CLIENT fausse (9). Décomposition sans perte : 369 745 lignes rejointes, 0 en trop, 0 perdue. Dénormalisation PANIER.PLACES_CONFIRMEES : 22 857 paniers mis à jour, 0 incohérence, 31 paniers déjà en sur-réservation.

**05_fiabilite.sql (L4)** — exécuté sans erreur. Triggers TRG_COMMANDE_CONTROLE (RG9, RG10), TRG_COMMANDE_AUDIT, TRG_COMMANDE_PLACES ; package PKG_COMMANDE. Tests (annulés par ROLLBACK) :
- T1 commande groupée Angers + Laval acceptée (groupe W00000001) ;
- T2 refus `ORA-20010: Sur-réservation refusée : panier 900002, 0 place(s) restante(s), 1 demandée(s)`, et la ligne d'Angers du même groupe est annulée (tout ou rien) ;
- T3 `ORA-20001: RG9 : commande passée … après le début du panier` ;
- T4 `ORA-20002: RG10 : montant 5 au lieu de 1 x 20 = 20` ;
- T5 annulation : la place est rendue ; l'audit trace 2 INSERT et 1 UPDATE (l'INSERT annulé de T2 n'y figure pas).

**06_* (L4, concurrence)** — panier 900100 à 1 place, deux sessions SQL Developer (feuille G10-coop + feuille non partagée).
- Version naïve (lecture sans verrou, pause 20 s) : B valide la commande 370105, puis A la 370106 → 2 places confirmées pour 1 : SUR-RÉSERVATION (anomalie de mise à jour perdue / lecture périmée).
- Version corrigée (SELECT … FOR UPDATE sur le panier) : B reste bloquée 16,5 s sur le verrou de A, puis `ORA-20010: Sur-réservation refusée : panier 900100, 0 place(s) restante(s), 1 demandée(s)` → 1 place confirmée, état OK.
- 07_nettoyage_tests.sql : panier de test supprimé, 369 745 commandes (valeurs de contrôle inchangées).

**03b_requetes_metier.sql (L2)** — 10 requêtes exécutées sans erreur (résultats dans resultats/03b_requetes_metier.txt). Constat : 05/12/2026 = 4 405 commandes contre 174 par jour en moyenne la semaine précédente ; 745 commandes « groupées » n'engagent qu'un seul site.

**08_performance.sql (L5)** — blocs lus (Buffers, DBMS_XPLAN ALLSTATS LAST) : Q1 2 265 → 22 (index couvrant sur la date) ; Q2 2 490 → 3 (vue matérialisée MV_CA_MOIS_SITE) ; Q3 2 484 → 1 700 (index couvrant) → 219 (colonne dénormalisée).

**09_* (L5 sécurité)** — `GRANT EXECUTE ON SYS.DBMS_RLS TO coop` en SYSTEM : `ORA-01031: privilèges insuffisants`. Essai en SYS par `CONNECT sys/oracle@… AS SYSDBA` dans le script : la feuille SQL Developer se fige, sans message. Résolution : politiques VPD posées par SYSTEM (09c). `CONNECT` dans un script SQL Developer ne fonctionne pas non plus (le script s'arrête) : une connexion SQL Developer par compte (G10-agent_angers, G10-agent_laval, G10-analyste_siege). Preuves : AGENT_ANGERS voit 169 685 commandes et 9 291 emails ; AGENT_LAVAL 81 766 commandes ; ANALYSTE_SIEGE retrouve C5 via la vue et reçoit ORA-00942 sur CLIENT et COMMANDE.

**10_* (L6)** — `PKG_DISTRIBUTION` ne compile pas : `PL/SQL: ORA-00904: "SQLERRM" : identificateur non valide` et `ORA-00984` (SQLERRM utilisé dans un INSERT) → message copié dans une variable. Vérification du compte distant par `SELECT USER FROM DUAL@LNK_ANGERS` : renvoie COOP (USER évalué en local) → `USER_USERS@LNK_ANGERS` renvoie SITE_ANGERS. Panne : `ORA-00031: session marquée pour fermeture` à la coupure des sessions de SITE_LAVAL (sans conséquence, désormais ignorée). Pendant la panne : vue globale `ORA-28000: The account is locked` via `ORA-02063` ; Angers et Le Mans disponibles ; commande Laval mise en attente puis rejouée à la reprise.

**Outil de synchronisation des fichiers** — un fichier modifié puis renvoyé sous le même nom restait dans son ancienne version sur le Mac (01_creation.sql, 10b_distribution.sql) : vérification systématique par somme md5 avant chaque exécution.

**nosql/lancer_nosql.sh (L6 MongoDB, L7)** — exécuté le 30/11 de 16:43 à 16:48, sans erreur (Oracle arrêté pendant le script faute de mémoire, puis redémarré). MongoDB : 369 745 commandes dans coop.commandes (clé { id_site, id_client }, zones ANGERS/LAVAL/LE_MANS → 169 685 / 81 766 / 118 294 par shard) et coop.commandes_hash (clé { id_client } hachée → 123 905 / 119 943 / 125 897). Requête id_site = 3 : SINGLE_SHARD (zones) contre SHARD_MERGE (hachée) ; historique du client 4376 : l'inverse. Catalogue : validation de schéma (refus « Document failed validation »), index texte, index composé (24 examinés / 24 renvoyés). Redis : 924 paniers de décembre chargés, script Lua de réservation (1, 0, -1 sur un panier de 2 places), 51 653 réservations/s (p50 0,535 ms), TTL de session vérifié.

## 1er décembre 2026 — Réexécution complète sur une base neuve (vérification)

Tous les scripts rejoués dans l'ordre (00 → 10f), sorties dans `resultats/verif/`, captures prises pour les annexes du rapport.

- **C1 à C9** : mêmes valeurs qu'avant (20 472 · 354 · 340 714 · 05/12/26 avec 4 405 · CA 9 231 000 / 4 415 718 / 6 391 489 · 12 426 · 31 · 1 770 · places par catégorie identiques).
- **L4** : T1 à T5 OK ; concurrence naïve = 2 places vendues pour 1 ; version corrigée = la session B attend 16,7 s puis reçoit ORA-20010.
- **L5 performance** (Buffers) : Q1 2 237 → 22 · Q2 2 433 → 3 · Q3 2 427 → 1 671 → 190 (dénormalisation).
- **L5 sécurité** : agent_angers voit 169 685 commandes, agent_laval 81 766, emails des autres sites masqués ; l'analyste ne voit que V_STATS_COMMANDES (ORA-00942 sur les tables).
- **L6** : fragments 169 685 / 81 766 / 118 294, reconstruction exacte (0 / 0), panne de Laval puis reprise : file rejouée, retour à 369 745 commandes.

Trois défauts trouvés seulement grâce à cette réexécution, et corrigés :

1. **09b : ORA-01921 puis ORA-01924** — les rôles ROLE_ANALYSTE et ROLE_AGENT_SITE survivent au `DROP USER coop CASCADE` (un rôle appartient à la base, pas au schéma) ; COOP ne peut ni les supprimer ni se les accorder. Correction : `00_utilisateur.sql` (SYSTEM) supprime ces rôles avant de recréer COOP.
2. **10b : requête 4 (« clients lavallois ») bloquée plus de 5 minutes** — sur une base neuve, l'optimiseur interrogeait le lien ligne par ligne. Correction : la liste des clients de Laval est rapatriée une seule fois (`WITH … /*+ MATERIALIZE */`), la requête répond en quelques secondes.
3. **10a/10b non rejouables après une annulation** — ORA-01940 (utilisateur de site encore connecté), ORA-02018 et ORA-02020 (liens encore ouverts). Corrections : 10a réessaie le DROP USER pendant 30 s le temps que les sessions tuées disparaissent ; 10b fait ROLLBACK puis ferme les liens ouverts avant de les supprimer.
