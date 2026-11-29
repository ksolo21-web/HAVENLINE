#!/usr/bin/env python3
"""Write a review-intake record, never an approval or live recipe."""
import argparse, hashlib, json, pathlib, re, subprocess, sys

p=argparse.ArgumentParser(description=__doc__)
p.add_argument("git_dir")
p.add_argument("verified_stage",type=pathlib.Path)
p.add_argument("source_candidate",help="full Git SHA of prospective base, not a release verdict")
a=p.parse_args()
def git(*args):
    return subprocess.check_output(["git","-C",a.git_dir,*args],text=True).strip()
if not re.fullmatch("[0-9a-f]{40}",a.source_candidate):
    p.error("supply an exact 40-character commit")
if git("rev-parse",a.source_candidate+"^{commit}")!=a.source_candidate:
    p.error("candidate is not the resolved commit")
stage=a.verified_stage.resolve()
sys.path.insert(0,str(stage/"tools/havenline/production"))
from reference_acceptance import acceptance_binding, policy_errors, load_json_strict
doc=stage/"Docs/Production"
def data(path): return load_json_strict(doc/path)
policy=data("REFERENCE_ACCEPTANCE_POLICY.json")
errors=policy_errors(policy)
if errors: raise ValueError(errors)
policy_sha=hashlib.sha256((doc/"REFERENCE_ACCEPTANCE_POLICY.json").read_bytes()).hexdigest()
validity={}
for task in ("T09","T10","T11"):
    graph=data("DEPENDENCY_GRAPH.json")["tasks"][task]
    invalid=data("APPROVAL_INVALIDATIONS.json")
    entries=[row for value in invalid.values() if isinstance(value,list)
             for row in value if isinstance(row,dict) and row.get("task_id")==task and row.get("status")=="ACTIVE"]
    validity[task]={"historical_graph":graph["status"],"active_holds":entries}
crosswalk="ReferenceRefresh/2026-11-27/TASK_REFERENCE_MATRIX_T01_T80.json"
row=next(x for x in data(crosswalk)["rows"] if x["task_id"]=="T11")
paths=("field_opening.tscn","field_opening.gd","field_inventory.gd","field_save.gd",
       "field_carry.gd","field_settlement_loop.gd","field_conveyors.gd","project.godot")
files={n:git("rev-parse",a.source_candidate+":HavenlineLevel1/"+n) for n in paths}
print(json.dumps({
    "review_input_only":True,
    "production_approval_allowed":False,
    "named_prospective_base_candidate":a.source_candidate,
    "active_root_tree":git("rev-parse",a.source_candidate+":HavenlineLevel1"),
    "active_source_blobs":files,
    "policy_binding_for_future_final_review":acceptance_binding("final"),
    "policy_sha256_verified":policy_sha,
    "baseline_status_not_a_candidate_approval":validity,
    "required_critics":row["required_critics_union"],
    "conditional_critics":row["conditional_critics"],
    "required_checks":row["acceptance_checks"],
    "source_scenario_ids_not_a_frozen_media_manifest":row["reference_scenario_ids"],
    "selected_render_starting_points_not_complete":row["selected_render_starting_points"],
    "blocking_evidence": [
        "New exact integrated runtime no longer merely prospective; owner and authorized route documented",
        "Resolved current T10 transaction/recipe/target, all persisted states and no shadow authority",
        "Approved recipe and catalogue, exact media ranges and all production asset hashes",
        "Fresh independent playback, visual signoff, physical accessibility and task performance"],
    "prior_48_checks": {"commit":"8ceba5a4c0d20adc6ec5e837540eed439ca94551",
                        "credit":"synthetic-payment flow only", "final_review_credit":False}
},sort_keys=True,indent=2))
