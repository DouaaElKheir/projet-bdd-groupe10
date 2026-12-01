# Data Storage Systems (SQL & NoSQL) — Groupe 10 · Coopérative agricole

Projet du module Data Storage Systems (Efrei). Organisation : coopérative agricole, siège à Paris et sites d'Angers, Laval et Le Mans. Opération groupée multi-sites : panier composé de produits de plusieurs fermes. Pic de trafic : fêtes de fin d'année (05/12/2026 : 4 405 commandes).

**Membres** : AMADOU SOUMANOU Raliatou · ANDRE Noa · EL KHEIR Douaa · FOMAT Gide

## Installation

Placer ce dépôt dans le kit du cours, sous `bdd-kit/1-oracle-mysql/scripts/groupe10` : ce dossier est monté dans le conteneur Oracle sous `/scripts/groupe10`, et les CSV de `donnees/` sont lus par des tables externes.

```bash
cd ~/bdd-kit/1-oracle-mysql/scripts
git clone https://github.com/DouaaElKheir/projet-bdd-groupe10.git groupe10
cd .. && docker compose up -d oracle
```

## Ordre d'exécution (SQL Developer, mode script F5)

| Étape | Connexion | Script |
| --- | --- | --- |
| 1 | system / oracle (FREEPDB1) | 00_utilisateur.sql |
| 2 | coop / coop | 01_creation.sql, 02_chargement.sql, 03_controles.sql, 03b_requetes_metier.sql |
| 3 | coop / coop | 04_normalisation.sql, 05_fiabilite.sql |
| 4 | coop, deux feuilles (dont une non partagée) | 06_concurrence_preparation.sql, 06_session_A_*.sql et 06_session_B_*.sql, 06_bilan.sql, 07_nettoyage_tests.sql (ordre détaillé en tête de 06_concurrence_preparation.sql) |
| 5 | coop / coop | 08_performance.sql |
| 6 | system, puis coop, puis system | 09a_securite_system.sql, 09b_securite.sql, 09c_politiques_system.sql |
| 7 | agent_angers / agent, agent_laval / agent, analyste_siege / analyste | 09d_preuve_agent.sql, 09e_preuve_analyste.sql |
| 8 | system puis coop, en alternance | 10a à 10f (fragmentation par site, panne de Laval, reprise) |
| 9 | Terminal | `bash nosql/lancer_nosql.sh` (MongoDB shardé et Redis ; arrête Oracle pendant le script, faute de mémoire, puis le redémarre) |

Valeurs de contrôle attendues : C1 20 472 · C2 354 (260 / 30 / 64) · C3 340 714 · C4 05/12/2026, 4 405 · C5 Angers 9 231 000, Laval 4 415 718, Le Mans 6 391 489 · C6 12 426 · C7 31 · C8 1 770 · C9 fromage 136 050, fruits 131 966, légumes 133 755, mixte 132 409, viande 133 507.

## Contenu

- `donnees/` : CSV du groupe 10 (données fictives)
- `0*.sql` à `10*.sql` : livrables L1 à L6 (Oracle)
- `nosql/` : L6 MongoDB shardé et L7 (MongoDB, Redis)
- `resultats/` : sorties des scripts lors de nos exécutions
- `JOURNAL.md` : journal de bord daté (décisions, erreurs avec leur message exact, résolutions)

Mots de passe de TP, pour un usage local uniquement. Usage de l'IA générative déclaré dans le rapport.
