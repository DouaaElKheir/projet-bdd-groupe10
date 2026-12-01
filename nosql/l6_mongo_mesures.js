// =====================================================================
// l6_mongo_mesures.js · L6 · Mesures qui justifient la clé de sharding
// =====================================================================
db = db.getSiblingDB('coop');
db.commandes.createIndex({ id_client: 1 });          // historique d'un client
db.commandes_hash.createIndex({ id_site: 1 });       // tableaux de bord par site

function parShard(coll) {
  const r = {};
  const st = db.getCollection(coll).aggregate([{ $collStats: { count: {} } }]).toArray();
  st.forEach(s => { r[s.shard] = s.count; });
  return r;
}
function cibles(coll, filtre) {
  const e = db.getCollection(coll).find(filtre).explain('executionStats');
  const w = e.queryPlanner.winningPlan;
  const shards = (w.shards || []).map(s => s.shardName);
  return { etape: w.stage, shards_interroges: shards.length, docs_examines: e.executionStats.totalDocsExamined,
           docs_renvoyes: e.executionStats.nReturned, ms: e.executionStats.executionTimeMillis };
}

print('\n=== 1. Volume chargé');
printjson({ commandes: db.commandes.countDocuments(), commandes_hash: db.commandes_hash.countDocuments() });

print('\n=== 2. Répartition mesurée des opérations par site (données)');
printjson(db.commandes.aggregate([{ $group: { _id: '$site', nb: { $sum: 1 } } }, { $sort: { _id: 1 } }]).toArray());

print('\n=== 3. Documents par shard');
printjson({ cle_site_zones: parShard('commandes'), cle_client_hashee: parShard('commandes_hash') });

print('\n=== 4. Requête « tableau de bord du site de Laval » (id_site = 3)');
printjson({ cle_site_zones: cibles('commandes', { id_site: 3 }), cle_client_hashee: cibles('commandes_hash', { id_site: 3 }) });

print('\n=== 5. Requête « historique du client 4376 »');
printjson({ cle_site_zones: cibles('commandes', { id_client: 4376 }),
            cle_site_zones_avec_site: cibles('commandes', { id_site: 2, id_client: 4376 }),
            cle_client_hashee: cibles('commandes_hash', { id_client: 4376 }) });

print('\n=== 6. Le pic du 05/12/2026 : où tombent les écritures ?');
const jour = { date_commande: { $gte: ISODate('2026-12-05T00:00:00Z'), $lt: ISODate('2026-12-06T00:00:00Z') } };
printjson({ total_du_jour: db.commandes.countDocuments(jour),
            par_site_donc_par_shard: db.commandes.aggregate([{ $match: jour }, { $group: { _id: '$site', nb: { $sum: 1 } } }, { $sort: { _id: 1 } }]).toArray() });
print('Avec une clé { date_commande: 1 } (croissante), ces 4 405 écritures tomberaient toutes dans le dernier chunk, donc sur un seul shard.');

print('\n=== 7. Part des commandes passées sur le site du client');
printjson(db.commandes.aggregate([{ $group: { _id: { $eq: ['$site_client', '$id_site'] }, nb: { $sum: 1 } } }]).toArray());

print('\n=== 8. Statut du sharding');
sh.status();
