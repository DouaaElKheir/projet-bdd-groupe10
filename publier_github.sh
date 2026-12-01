#!/bin/bash
# Crée le dépôt public DouaaElKheir/projet-bdd-groupe10 et y pousse le projet,
# un commit par livrable, avec TON compte git.
# Usage : bash ~/Downloads/bdd-kit/1-oracle-mysql/scripts/groupe10/publier_github.sh
set -e
cd "$(dirname "$0")"
REPO=projet-bdd-groupe10
[ -d .git ] && { echo "Un dépôt git existe déjà ici : rien n'est fait."; exit 1; }
git init -q -b main
c() { msg="$1"; shift; git add -- "$@"; git commit -q -m "$msg" && echo "commit : $msg"; }
c "Données du groupe 10, README et .gitignore" README.md .gitignore donnees
c "L1 : compte COOP, modèle et contraintes nommées" 00_utilisateur.sql 01_creation.sql
c "L2 : chargement par tables externes, valeurs de contrôle et 10 requêtes métier" 02_chargement.sql 03_controles.sql 03b_requetes_metier.sql
c "L3 : fichier à plat, dépendances fonctionnelles, dénormalisation" 04_normalisation.sql
c "L4 : triggers, audit, package tout ou rien, anomalie de concurrence" 05_fiabilite.sql 06_*.sql 07_nettoyage_tests.sql
c "L5 : plans avant/après, vue matérialisée, rôles, VPD et masquage" 08_performance.sql 09*.sql
c "L6 : fragmentation par site, liens, panne et reprise, MongoDB shardé" 10*.sql nosql/gen_json.py nosql/l6_mongo_setup.js nosql/l6_mongo_mesures.js
c "L7 : Redis (réservation atomique) et MongoDB (catalogue, recommandations)" nosql/gen_redis.py nosql/l7_mongo.js nosql/l7_redis.sh nosql/lancer_nosql.sh
c "Journal de bord et résultats d'exécution" JOURNAL.md resultats publier_github.sh
if command -v gh >/dev/null 2>&1; then
  gh repo create "DouaaElKheir/$REPO" --public --source . --remote origin --push
  gh api -X PUT "repos/DouaaElKheir/$REPO/collaborators/dianaallam" -f permission=push >/dev/null \
    && echo "Invitation envoyée à dianaallam."
else
  echo
  echo "gh n'est pas installé. Crée le dépôt PUBLIC vide « $REPO » sur https://github.com/new"
  echo "(sans README), puis lance :"
  echo "  git remote add origin https://github.com/DouaaElKheir/$REPO.git && git push -u origin main"
  echo "Ensuite : Settings > Collaborators > Add people > dianaallam"
fi
