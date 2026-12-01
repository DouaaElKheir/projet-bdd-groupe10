import sys, csv, json
from datetime import datetime
src, out = sys.argv[1], sys.argv[2]
villes={'2':'Angers','3':'Laval','4':'Le Mans'}
pan={r['id_panier']:r for r in csv.DictReader(open(f"{src}/paniers.csv",encoding='utf-8'))}
cli={r['id_client']:r['id_ferme'] for r in csv.DictReader(open(f"{src}/clients.csv",encoding='utf-8'))}
n=0
with open(f"{out}/commandes.json","w",encoding='utf-8') as f:
    for r in csv.DictReader(open(f"{src}/commandes.csv",encoding='utf-8')):
        p=pan.get(r['id_panier'])
        if p is None or float(r['montant'])<0 or r['date_commande']>p['debut']: continue
        d={"_id":int(r['id_commande']),"id_client":int(r['id_client']),"site_client":int(cli[r['id_client']]),
           "id_site":int(p['id_ferme']),"site":villes[p['id_ferme']],
           "date_commande":{"$date":r['date_commande'].replace(' ','T')+"Z"},
           "panier":{"id":int(p['id_panier']),"categorie":p['categorie'],"debut":{"$date":p['debut'].replace(' ','T')+"Z"},"prix":float(p['prix_unitaire'])},
           "nb_places":int(r['nb_places']),"montant":float(r['montant']),"statut":r['statut']}
        if r['id_groupe']: d["id_groupe"]=r['id_groupe']
        f.write(json.dumps(d,ensure_ascii=False)+"\n"); n+=1
m=0
with open(f"{out}/paniers.json","w",encoding='utf-8') as f:
    for p in pan.values():
        d={"_id":int(p['id_panier']),"libelle":p['libelle'],"categorie":p['categorie'],"id_site":int(p['id_ferme']),
           "site":villes[p['id_ferme']],"debut":{"$date":p['debut'].replace(' ','T')+"Z"},"duree_minutes":int(p['duree_minutes']),
           "capacite":int(p['capacite']),"prix":float(p['prix_unitaire'])}
        f.write(json.dumps(d,ensure_ascii=False)+"\n"); m+=1
print(n,m)
