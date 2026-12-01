# Génère les commandes Redis (protocole RESP) : places restantes des paniers
# de décembre 2026, calculées sur les commandes VALIDES CONFIRMÉES des CSV.
import sys, csv
src, out = sys.argv[1], sys.argv[2]
pan = {r['id_panier']: r for r in csv.DictReader(open(f"{src}/paniers.csv", encoding='utf-8'))}
occ = {}
for r in csv.DictReader(open(f"{src}/commandes.csv", encoding='utf-8')):
    p = pan.get(r['id_panier'])
    if p is None or float(r['montant']) < 0 or r['date_commande'] > p['debut'] or r['statut'] != 'CONFIRMEE':
        continue
    occ[r['id_panier']] = occ.get(r['id_panier'], 0) + int(r['nb_places'])
def resp(*a):
    s = f"*{len(a)}\r\n"
    for x in a:
        x = str(x).encode('utf-8'); s += f"${len(x)}\r\n" + x.decode('utf-8') + "\r\n"
    return s
n = 0
with open(f"{out}/redis_places.resp", "w", encoding='utf-8', newline='') as f:
    for pid, p in pan.items():
        if p['debut'][:7] != '2026-12':
            continue
        reste = max(int(p['capacite']) - occ.get(pid, 0), 0)
        f.write(resp('SET', f"places:{pid}", reste))
        f.write(resp('SADD', f"paniers:site:{p['id_ferme']}:2026-12", pid))
        n += 1
print(n, "paniers de décembre 2026 chargés")
