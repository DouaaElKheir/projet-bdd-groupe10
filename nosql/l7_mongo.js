// =====================================================================
// l7_mongo.js · L7 · MongoDB : catalogue des paniers et recommandations
// Besoin : la page « Paniers disponibles » (recherche par mot, site, date) et
// « Vous aimerez aussi » : des lectures très nombreuses au moment du pic, sur
// des documents qui évoluent (on pourra ajouter le contenu, les producteurs,
// les allergènes sans migration de schéma).
// =====================================================================
db = db.getSiblingDB('coop');

print('\n=== 1. Validation du schéma des paniers');
db.runCommand({ collMod: 'paniers', validator: { $jsonSchema: {
  bsonType: 'object', required: ['libelle', 'categorie', 'id_site', 'debut', 'capacite', 'prix'],
  properties: { categorie: { enum: ['fromage', 'fruits', 'légumes', 'mixte', 'viande'] },
                capacite: { bsonType: 'int', minimum: 1 }, prix: { bsonType: 'double', minimum: 0 } } } },
  validationLevel: 'strict' });
try { db.paniers.insertOne({ libelle: 'Panier test', categorie: 'bonbons', id_site: 2, debut: new Date(), capacite: 5, prix: 10.0 }); }
catch (e) { print('Refus attendu : ' + e.message.substring(0, 120)); }

print('\n=== 2. Index texte et index composé');
db.paniers.createIndex({ libelle: 'text', categorie: 'text', site: 'text' }, { default_language: 'french', name: 'txt_paniers' });
db.paniers.createIndex({ id_site: 1, categorie: 1, debut: 1 });

print('\n=== 3. Recherche « fromage Laval » parmi les paniers de décembre 2026');
const dec = { $gte: ISODate('2026-12-01T00:00:00Z'), $lt: ISODate('2027-01-01T00:00:00Z') };
printjson(db.paniers.find({ $text: { $search: 'fromage Laval' }, debut: dec },
  { _id: 1, libelle: 1, site: 1, debut: 1, prix: 1, score: { $meta: 'textScore' } })
  .sort({ score: { $meta: 'textScore' } }).limit(5).toArray());

print('\n=== 4. Paniers de viande à Angers la semaine du 14/12/2026 (index composé)');
const e = db.paniers.find({ id_site: 2, categorie: 'viande', debut: { $gte: ISODate('2026-12-14T00:00:00Z'), $lt: ISODate('2026-12-21T00:00:00Z') } }).explain('executionStats');
printjson({ docs_renvoyes: e.executionStats.nReturned, docs_examines: e.executionStats.totalDocsExamined,
            index: JSON.stringify(e.queryPlanner.winningPlan).match(/id_site_1_categorie_1_debut_1/) ? 'id_site_1_categorie_1_debut_1' : 'autre' });

print('\n=== 5. Recommandation : pour les clients qui achètent du fromage au Mans,');
print('    quelles autres catégories achètent-ils le plus ? (co-achats)');
printjson(db.commandes.aggregate([
  { $match: { id_site: 4, statut: 'CONFIRMEE' } },
  { $group: { _id: '$id_client', cats: { $addToSet: '$panier.categorie' } } },
  { $match: { cats: 'fromage' } },
  { $unwind: '$cats' }, { $match: { cats: { $ne: 'fromage' } } },
  { $group: { _id: '$cats', clients: { $sum: 1 } } }, { $sort: { clients: -1 } }
], { allowDiskUse: true }).toArray());

print('\n=== 6. Le même résultat pour un client précis (client 1658, Le Mans) : catégories qu\'il n\'a jamais prises');
const deja = db.commandes.distinct('panier.categorie', { id_client: 1658 });
printjson({ deja_achetees: deja, a_proposer: ['fromage', 'fruits', 'légumes', 'mixte', 'viande'].filter(c => !deja.includes(c)) });
