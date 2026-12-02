import ast, hashlib, json, pathlib, re, shutil
P=pathlib.Path
late=P("Data/levels/world1_l11_l50.json")
combined=P("Data/levels/t85_rev7_w1_l01_l50.csv")
cp=P("Data/levels/t85_rev7_source_contract.json")
vp=P("Data/levels/verify_world1_l11_l50.py")
ep=P("Data/levels/world1_l01_l10.json")
sha=lambda data:hashlib.sha256(data).hexdigest()
orig="18f8dc3b9a45c294867b45fdfe90a898d9d2b358"
succ="cf5061134d349b6cbefc7ed8f1fd5f9501747479"
contract=json.loads((P('original')/cp).read_text())
assert contract["pr119_commit"]==orig
paths=list(contract["pr119_files_sha256"])
assert len(paths)==4
for p,d in contract["pr119_files_sha256"].items():assert sha((P('original')/p).read_bytes())==d
before=json.loads((P('original')/ep).read_text())
after=json.loads((P('successor')/ep).read_text())
def differences(a,b,here=()):
 if type(a) is type(b) and isinstance(a,dict) and a.keys()==b.keys():return [x for k in a for x in differences(a[k],b[k],here+(k,))]
 if type(a) is type(b) and isinstance(a,list) and len(a)==len(b):return [x for i,k in enumerate(a) for x in differences(k,b[i],here+(i,))]
 return [] if type(a) is type(b) and a==b else [here]
delta=differences(before,after)
assert len(delta)==1 and delta[0][-1]=='t85_source',delta
assert (P('original')/paths[1]).read_bytes()==(P('successor')/paths[1]).read_bytes()
for p in paths:
 if p.endswith('.py'):
  t=[ast.parse((P(n)/p).read_text()) for n in ('original','successor')]
  for k in t:
   assert isinstance(k.body[0],ast.Expr) and isinstance(k.body[0].value,ast.Constant)
   k.body.pop(0)
  assert ast.dump(t[0])==ast.dump(t[1])
print("Early JSON changes:",delta,"; CSV byte-identical; verifier executable AST identical")
for name in ('inherited','repair-old','repair-new','mixed','tampered'):
 shutil.copytree('original',name)
 if name not in ('repair-old',):
  for p in paths: shutil.copyfile(P('successor')/p,P(name)/p)
 if name=='mixed':
  shutil.copyfile(P('original')/ep,P(name)/ep)
 if name=='tampered':
  f=P(name)/'Docs/Design/L1-10-level-spec.md'
  f.write_text(f.read_text()+'\nUnreviewed docs.\n')
 if name!='inherited':
  c=dict(contract,pr119_source_compatible_successor={"commit":succ,"files_sha256":{p:sha((P('successor')/p).read_bytes()) for p in paths}})
  ct=json.dumps(c,indent=2,ensure_ascii=False)+'\n'
  (P(name)/cp).write_text(ct)
  v=(P(name)/vp).read_text()
  v,n=re.subn(r'CONTRACT_SHA256 = "[0-9a-f]{64}"',f'CONTRACT_SHA256 = "{sha(ct.encode())}"',v)
  assert n==1
  start=v.index('    def pin119():')
  end=v.index('    results.check("PIN119", pin119)',start)
  v=v[:start]+'''    def pin119():
        original = expected["pr119_files_sha256"]
        successor = expected["pr119_source_compatible_successor"]
        demand(set(original) == set(successor["files_sha256"]), "PR119 candidate path set differs")
        actual = {name: sha((repo / name).read_bytes()) for name in original}
        for commit, hashes in ((expected["pr119_commit"], original),
                               (successor["commit"], successor["files_sha256"])):
            if actual == hashes:
                return f"4/4 source files match coherent pinned PR119 edition {commit[:8]}"
        mismatches = [name for name, digest in actual.items()
                      if digest not in (original[name], successor["files_sha256"][name])]
        demand(False, "no coherent PR119 edition; " + (", ".join(mismatches) or "mixed pinned files"))
'''+v[end:]
  (P(name)/vp).write_text(v)
 assert all((P(name)/p).read_bytes()==(P('original')/p).read_bytes() for p in (late,combined))
print("Frozen L11–50 JSON and joined CSV hashes",sha((P("original")/late).read_bytes()),sha((P("original")/combined).read_bytes()))
