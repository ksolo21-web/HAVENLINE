from hashlib import sha256
import json, pathlib, zipfile
z=pathlib.Path("run.zip")
digest=sha256(z.read_bytes()).hexdigest()
assert digest=="c4e65cc3524a2433f9885f93e64f6a07fe706dc09daab2931ea5c67161946313"
suites={"qa_camp_gate_routes":("CAMP_GATE_ROUTES",22),
 "qa_camp_raid":("CAMP_RAID_TESTS",53),"qa_field_camp_controls":("RESULT",20),
 "qa_field_run_input":("FIELD_RUN",22),"qa_t11_basic_placement":("T11_BASIC_PLACEMENT",29)}
with zipfile.ZipFile(z) as use:
    assert set(use.namelist())==set(n+".log" for n in suites)|{"import.log","revision.txt"}
    rev,tree=use.read("revision.txt").decode().splitlines()
    assert rev=="2d0dc4932bfaf3694cb1fc43d467539c094297b3"
    assert tree=="98452ed03810338e1c18132a50ea97e09cb99bc2"
    report={"run":46539412971,"artifact":15436311104,"archive_sha256":digest,
        "artifact_expires_utc":"2026-12-14T23:50:51Z","commit":rev,"game_tree":tree,"suites":{}}
    for suite,(prefix,count) in suites.items():
        raw=use.read(suite+".log")
        data=[json.loads(line[len(prefix)+1:]) for line in raw.decode().splitlines() if line.startswith(prefix+" ")]
        assert data
        rows=[]
        for row in data:
            checks=row.get("checks",row)
            if isinstance(checks,dict):
                assert all(value is True for value in checks.values())
                names=list(checks)
            else:
                assert all(isinstance(name,str) for name in checks) and not row.get("failures")
                names=checks
            warnings=[l for l in raw.decode().splitlines() if l.startswith(("WARNING:","ERROR:","SCRIPT ERROR:"))]
            rows.append(dict(count=len(names),checks=names,checkpoint=row.get("checkpoint")))
        assert sum(x["count"] for x in rows)==count,(suite,rows)
        report["suites"][suite]={"log_sha256":sha256(raw).hexdigest(),"recognized_warnings":warnings,"phases":rows}
    report["total_checks"]=sum(sum(p["count"] for p in s["phases"]) for s in report["suites"].values())
    assert report["total_checks"]==146
    report["import_log_sha256"]=sha256(use.read("import.log")).hexdigest()
print(json.dumps(report,indent=2))
