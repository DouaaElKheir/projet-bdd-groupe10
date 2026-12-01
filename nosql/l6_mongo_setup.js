// =====================================================================
// l6_mongo_setup.js · L6 · MongoDB shardé · Groupe 10
// Exécuté sur le routeur mongos AVANT le chargement (mongoimport).
// Deux collections pour comparer deux clés de sharding sur les mêmes données :
//   coop.commandes       clé { id_site: 1, id_client: 1 } + une zone par site
//                        (shard1 = Angers, shard2 = Laval, shard3 = Le Mans)
//   coop.commandes_hash  clé { id_client: "hashed" } (répartition uniforme)
// =====================================================================
db = db.getSiblingDB('coop');
db.commandes.drop(); db.commandes_hash.drop(); db.paniers.drop();
try { sh.removeRangeFromZone('coop.commandes', { id_site: 2, id_client: MinKey() }, { id_site: 3, id_client: MinKey() }); } catch (e) {}
try { sh.removeRangeFromZone('coop.commandes', { id_site: 3, id_client: MinKey() }, { id_site: 4, id_client: MinKey() }); } catch (e) {}
try { sh.removeRangeFromZone('coop.commandes', { id_site: 4, id_client: MinKey() }, { id_site: 5, id_client: MinKey() }); } catch (e) {}

sh.enableSharding('coop');
sh.addShardToZone('shard1-rs', 'ANGERS');
sh.addShardToZone('shard2-rs', 'LAVAL');
sh.addShardToZone('shard3-rs', 'LE_MANS');
sh.updateZoneKeyRange('coop.commandes', { id_site: 2, id_client: MinKey() }, { id_site: 3, id_client: MinKey() }, 'ANGERS');
sh.updateZoneKeyRange('coop.commandes', { id_site: 3, id_client: MinKey() }, { id_site: 4, id_client: MinKey() }, 'LAVAL');
sh.updateZoneKeyRange('coop.commandes', { id_site: 4, id_client: MinKey() }, { id_site: 5, id_client: MinKey() }, 'LE_MANS');

printjson(sh.shardCollection('coop.commandes', { id_site: 1, id_client: 1 }));
printjson(sh.shardCollection('coop.commandes_hash', { id_client: 'hashed' }));
print('Zones : ' + JSON.stringify(db.getSiblingDB('config').tags.find({}, { _id: 0, tag: 1, min: 1, max: 1 }).toArray()));
