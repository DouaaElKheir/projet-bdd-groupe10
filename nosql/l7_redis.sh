#!/bin/bash
# =====================================================================
# l7_redis.sh · L7 · Redis : places restantes en temps réel le jour du pic
# Besoin : le 05/12/2026, 4 405 commandes arrivent en une journée (moyenne : 190).
# Chaque commande doit vérifier ET décrémenter les places d'un panier, de façon
# atomique, sans faire attendre les autres. Redis garde un compteur par panier ;
# un script Lua fait « vérifier puis décrémenter » en une seule opération.
# Oracle reste la référence : la commande y est écrite ensuite (écriture différée).
# =====================================================================
R="docker exec -i redis redis-cli"
echo "=== 1. Chargement des places restantes (paniers de décembre 2026)"
$R FLUSHDB
$R --pipe < "$(dirname "$0")/redis_places.resp"
echo "clés chargées : $($R DBSIZE)"
echo "paniers de décembre à Laval : $($R SCARD paniers:site:3:2026-12)"

echo; echo "=== 2. Script Lua de réservation atomique"
SHA=$($R SCRIPT LOAD "local r = tonumber(redis.call('GET', KEYS[1]) or '-1') if r < 0 then return -2 end if r < tonumber(ARGV[1]) then return -1 end return redis.call('DECRBY', KEYS[1], ARGV[1])")
echo "script chargé : $SHA"
echo "(renvoie les places restantes après réservation, -1 si complet, -2 si panier inconnu)"

echo; echo "=== 3. Test : panier de test à 2 places, trois réservations d'une place"
$R SET places:test 2 >/dev/null
for i in 1 2 3; do echo "réservation $i -> $($R EVALSHA $SHA 1 places:test 1)"; done

echo; echo "=== 4. Débit mesuré (100 000 réservations, 50 clients simultanés)"
$R SET places:bench 100000000 >/dev/null
docker exec redis redis-benchmark -q -n 100000 -c 50 EVALSHA $SHA 1 places:bench 1
echo "places:bench après le test : $($R GET places:bench) (100000000 - 100000 = 99900000 attendu)"

echo; echo "=== 5. Panier de session avec durée de vie (RGPD : effacement automatique)"
$R HSET session:client:4376 panier:12345 2 panier:22287 1 >/dev/null
$R EXPIRE session:client:4376 1800 >/dev/null
echo "contenu : $($R HGETALL session:client:4376 | tr '\n' ' ')"
echo "durée de vie restante (s) : $($R TTL session:client:4376)"
$R SET session:demo x EX 2 >/dev/null; sleep 3
echo "clé expirée au bout de 2 s : EXISTS -> $($R EXISTS session:demo)"

echo; echo "=== 6. Mémoire utilisée"
$R INFO memory | grep -E "^used_memory_human|^maxmemory_human"
