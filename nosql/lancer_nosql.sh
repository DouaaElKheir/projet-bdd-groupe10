#!/bin/bash
# =====================================================================
# lancer_nosql.sh · L6 (MongoDB shardé) et L7 (MongoDB + Redis) · Groupe 10
# Usage (depuis n'importe où) :
#   bash ~/Downloads/bdd-kit/1-oracle-mysql/scripts/groupe10/nosql/lancer_nosql.sh
# Durée : 5 à 10 minutes. Docker n'a que ~3,7 Go de mémoire : Oracle est arrêté
# pendant le script puis redémarré à la fin.
# Résultats : groupe10/resultats/nosql_*.txt
# =====================================================================
set -u
ICI="$(cd "$(dirname "$0")" && pwd)"
G10="$(dirname "$ICI")"
KIT="$(cd "$G10/../../.." && pwd)"
RES="$G10/resultats"; mkdir -p "$RES"
DON="$KIT/donnees/groupe10"; mkdir -p "$DON"
LOG="$RES/nosql_journal.txt"; : > "$LOG"
log() { echo "[$(date +%H:%M:%S)] $*" | tee -a "$LOG"; }

log "0. Préparation des fichiers JSON et Redis à partir des CSV"
python3 "$ICI/gen_json.py" "$G10/donnees" "$DON" 2>&1 | tee -a "$LOG"
python3 "$ICI/gen_redis.py" "$G10/donnees" "$ICI" 2>&1 | tee -a "$LOG"
cp "$ICI"/l6_mongo_setup.js "$ICI"/l6_mongo_mesures.js "$ICI"/l7_mongo.js "$DON/"

log "1. Arrêt d'Oracle (mémoire)"
docker stop oracle-bdd >>"$LOG" 2>&1

log "2. Démarrage du cluster MongoDB et initialisation"
(cd "$KIT/2-mongodb-cluster" && docker compose up -d) >>"$LOG" 2>&1
(cd "$KIT/2-mongodb-cluster" && docker compose --profile init run --rm init) >>"$LOG" 2>&1
log "   shards : $(docker exec mongos mongosh --quiet --eval 'db.adminCommand({listShards:1}).shards.map(s=>s._id).join(", ")')"

log "3. L6 : collections shardées et zones"
docker exec mongos mongosh --quiet --file /donnees/groupe10/l6_mongo_setup.js > "$RES/nosql_l6_setup.txt" 2>&1

log "4. Chargement de 369 745 commandes dans les deux collections (mongoimport)"
for c in commandes commandes_hash; do
  docker exec mongos mongoimport --quiet --host localhost:27017 --db coop --collection $c \
     --file /donnees/groupe10/commandes.json --numInsertionWorkers 2 >>"$LOG" 2>&1
  log "   $c chargée"
done
docker exec mongos mongoimport --quiet --host localhost:27017 --db coop --collection paniers \
   --file /donnees/groupe10/paniers.json >>"$LOG" 2>&1
log "   paniers chargés"

log "5. L6 : mesures"
docker exec mongos mongosh --quiet --file /donnees/groupe10/l6_mongo_mesures.js > "$RES/nosql_l6_mesures.txt" 2>&1

log "6. L7 : MongoDB catalogue et recommandations"
docker exec mongos mongosh --quiet --file /donnees/groupe10/l7_mongo.js > "$RES/nosql_l7_mongo.txt" 2>&1

log "7. Arrêt du cluster MongoDB, démarrage de Redis"
(cd "$KIT/2-mongodb-cluster" && docker compose stop) >>"$LOG" 2>&1
(cd "$KIT/3-nosql" && docker compose --profile redis up -d) >>"$LOG" 2>&1
sleep 3

log "8. L7 : Redis"
bash "$ICI/l7_redis.sh" > "$RES/nosql_l7_redis.txt" 2>&1

log "9. Arrêt de Redis, redémarrage d'Oracle"
(cd "$KIT/3-nosql" && docker compose --profile redis stop) >>"$LOG" 2>&1
docker start oracle-bdd >>"$LOG" 2>&1
log "TERMINÉ. Résultats dans $RES"
