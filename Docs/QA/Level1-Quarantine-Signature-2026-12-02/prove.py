"""Isolated structural quarantine proof against pinned PR #131 runner."""
from dataclasses import replace
import importlib.util, json, os, pathlib, sys, tempfile, xml.etree.ElementTree as ET

path=pathlib.Path(sys.argv[1]).resolve()
s=importlib.util.spec_from_file_location("runner",path)
m=importlib.util.module_from_spec(s)
sys.modules[s.name]=m
s.loader.exec_module(m)

def signature(log):
    assertions, engine=[] , []
    decode=json.JSONDecoder()
    for line in log.read_text(encoding="utf-8",errors="replace").splitlines():
        line=m.ANSI.sub("",line).rstrip()
        if m.ERROR.match(line):engine.append(line)
        if "{" not in line:continue
        try:value,_=decode.raw_decode(line[line.index("{"):])
        except ValueError:continue
        failures=value.get("failures") if isinstance(value,dict) else None
        if isinstance(failures,list) and failures:
            assertions.extend(failures)
    return {"assertions":assertions,"engine_diagnostics":engine}

def strict(row,output,rule):
    expected=rule.get("expected_signature")
    if row.raw_status=="PASS":
        return replace(row,unexpected=True,reason="Expected failure passed; remove entry.")
    actual={"raw_status":row.raw_status,"exit_code":row.exit_code,
            **signature(output/row.log)}
    allowed=(isinstance(expected,dict) and expected.get("raw_status")=="FAIL"
             and bool(expected.get("assertions")) and actual==expected)
    return replace(row,status="QUARANTINED" if allowed else row.raw_status,
                   unexpected=not allowed,
                   reason=row.reason if allowed else "Missing or changed expected failure: "+row.reason)

cases=[
 ("known", 'printf "%s\\n" "ERROR: Known assertion A" \'QA {"failures":["Known assertion A"]}\'; exit 1',True),
 ("changed-assertion",'printf "%s\\n" "ERROR: Known assertion B" \'QA {"failures":["Known assertion B"]}\'; exit 1',False),
 ("timeout","sleep 4",False),
 ("script-error",'printf "%s\\n" "SCRIPT ERROR: Cannot parse scene"; exit 0',False),
 ("assertion-plus-error",'printf "%s\\n" "ERROR: Known assertion A" \'QA {"failures":["Known assertion A"]}\' "SCRIPT ERROR: New failure after report"; exit 1',False),
 ("assertion-wrong-code",'printf "%s\\n" "ERROR: Known assertion A" \'QA {"failures":["Known assertion A"]}\'; exit 2',False),
 ("same-text-without-report",'printf "%s\\n" "ERROR: Known assertion A"; exit 1',False),
 ("unexpected-pass",'printf "%s\\n" \'QA {"failures":[]}\'; exit 0',False)
]
rows=[]
with tempfile.TemporaryDirectory(prefix="havenline-ci-review-") as td:
    root=pathlib.Path(td)
    project=root/"project";project.mkdir()
    out=root/"out"
    rule={"status":"expected_fail","reason":"Known assertion A","owner_pr":131,
          "timeout_seconds":1,"expected_signature":{"raw_status":"FAIL","exit_code":1,
          "assertions":["Known assertion A"],"engine_diagnostics":["ERROR: Known assertion A"]}}
    for label,body,accepted in cases:
        fake=root/label;fake.write_text("#!/bin/sh\n"+body+"\n");fake.chmod(0o755)
        old=m.run_suite(project,label+".gd",str(fake),out,rule)
        revised=strict(old,out,rule);rows.append(revised)
        assert (not revised.unexpected)==accepted
        assert old.unexpected==(label=="unexpected-pass")
        if label=="known":
            missing={k:v for k,v in rule.items() if k!="expected_signature"}
            assert strict(old,out,missing).unexpected
        print(f"{label}: raw={old.raw_status}; old={old.status}; strict={revised.status}; fails_gate={revised.unexpected}")
    junit=root/"junit.xml"
    m.write_junit(junit,rows)
    props=ET.parse(junit).getroot().attrib
    assert (props["tests"],props["failures"],props["skipped"])==("8","7","1")
    print("JUnit tests=8 failures=7 skipped=1; missing signature also rejected")
