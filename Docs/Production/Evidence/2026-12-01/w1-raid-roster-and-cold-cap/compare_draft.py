import collections, hashlib, json, sys
from pathlib import Path
root=Path(sys.argv[1])
pins={
 "world1_l01_l10.json":"6cb365817e168c251e8c4eb66663d38714279af8bd1fa94d4ed7d3e6a635fdef",
 "world1_l11_l50.json":"e8f80712403dc8f755a9b68c0a639a1129239f6fe3035e974941f079138483aa",
}
rows=[]
for file,digest in pins.items():
 b=(root/file).read_bytes()
 assert hashlib.sha256(b).hexdigest()==digest
 rows.extend(json.loads(b)["levels"])
assert [r["local_level"] for r in rows]==list(range(1,51))
groups=collections.defaultdict(list)
for row in rows:
 raid=row["raid"]
 groups[tuple(raid[k] for k in ("raiders_incl_alphas","alphas","gate_hp"))].append(row["local_level"])
expected={(3,1,26):list(range(1,11)),(7,1,50):list(range(11,21)),(8,2,52):list(range(21,31)),(10,2,54):list(range(31,41)),(10,3,56):list(range(41,51))}
assert dict(groups)==expected
for (members,alphas,hp),levels in groups.items():
 print(f'L{levels[0]}-L{levels[-1]}: {members} raiders, {alphas} alphas, {hp} gate HP')
print("RESULT: pinned 50-row comparison passed (not runtime parity)")
