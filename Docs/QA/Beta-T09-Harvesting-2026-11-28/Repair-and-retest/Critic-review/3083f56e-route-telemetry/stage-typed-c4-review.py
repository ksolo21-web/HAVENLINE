"""Stage the C4 source-readback exhibits without changing the earlier two review inputs."""
import argparse
import hashlib
import json
from pathlib import Path
import shutil

p = argparse.ArgumentParser()
for name in ("original","chronological","sidecar","review"):
    p.add_argument("--"+name,type=Path,required=True)
a = p.parse_args()


def sha(path):
    with path.open("rb") as stream:
        return hashlib.file_digest(stream,"sha256").hexdigest()


def read(file):
    return json.loads(file.read_bytes())


def copy(original, relative):
    path = a.review / relative
    path.parent.mkdir(parents=True,exist_ok=True)
    shutil.copyfile(original,path)
    assert sha(original) == sha(path)
    return path


first = a.original
prior = a.chronological
root = a.review
(root/"Review").mkdir(parents=True,exist_ok=True)
for directory in ("Docs","tools"):
    for path in (prior/directory).rglob("*"):
        if path.is_file() and "__pycache__" not in path.parts:
            copy(path, path.relative_to(prior))
for name in ("bind-native-c4-exhibits.py","freeze-specialist-input.py","run-bounded-specialist.py",
             "run-temporal-specialist.sh","seal-temporal-review.py"):
    copy(prior/name,name)
copy(prior/"Evidence/Current-candidate-binding.json","Evidence/Current-candidate-binding.json")
old = read(prior/"Review/C4-original-exhibit-selection.json")
rows = []
def row(original, name, category, crop, observation, timing):
    copied = copy(original, "Evidence/Originals/" + name + original.suffix.lower())
    rows.append({"id":name,"category":category,
                 "scene":"Reference B" if category == "locked_reference" else "res://field_opening.tscn",
                 "observation":observation,
                 "original":str(copied),"original_sha256":sha(copied),"crop_ltrb":crop,"timing":timing})


def exact_prior(old_index, name, observation):
    prior_row = old["frames"][old_index]
    source = Path(prior_row["original"])
    assert sha(source) == prior_row["original_sha256"]
    row(source,name,prior_row["category"],prior_row["crop_ltrb"],observation,prior_row["timing"])


def source_frame(route, filename, name, category, crop, observation, tick=None):
    source = first/"Evidence"/route/"Original-frames"/filename
    f = int(filename[:5])
    timing = {"route_id":route,"native_engine_render_frame":f,
              "video_time_from_first_kept_frame":{"numerator":f-107,"denominator":30,"unit":"second"}}
    if tick is not None:
        timing["physics_tick_from_route_start"] = tick
    row(source,name,category,crop,observation,timing)


exact_prior(0, "01-South-first-brace-visible",
            "South. First wolf brace with the local exclamation triangle beside its health bar. Player HP 30.")
exact_prior(2, "02-South-first-bite-missed",
            "South. Recovery from first bite. Danger has downgraded to Wolves nearby, the local mark changes and HP stays 30.")
exact_prior(3, "03-South-second-brace-visible",
            "South. A later committed brace by that same wolf. Exclamation triangle returns and HP is still 30.")
exact_prior(4, "04-South-second-bite-lands",
            "South. Second bite lands. The small minus-four next to the warning, held cargo feedback and 26/30 HP are separate.")
exact_prior(5, "05-South-quiet-passive-advice",
            "South. Later calm movement. A real Pack pickup receipt and optional gather or store advice occupy separate existing labels.")
source_frame("south","00415-HUD-Mining-stone-starter-stone.jpg",
             "06-South-continuing-to-mining","gameplay_state",[0,0,1110,610],
             "South. The player keeps moving and actually mines stone after inspecting Pack. The label describes the new accepted source.")
exact_prior(9, "07-East-quiet-ore-after-auto-pickup",
            "East. Independent peaceful route. The first ore was automatically credited. The source has cleared and only then does optional advice appear.")
exact_prior(10, "08-East-same-ore-mining-after-renewal",
            "East. The same physical ore returned after five seconds and a genuine hit sets the context label Mining metal ore.")
exact_prior(8, "09-East-inward-open-gate",
            "East. The open perimeter crossing automatically shows In Camp and leaves the current carried materials visible.")
source_frame("east","01161-Unloading-partial-shelf-receipt.jpg",
             "10-East-partial-physical-shelf-arrival","feedback_state",[0,0,1010,597],
             "East. Unloading has credited the first ten displayed stone units while six real physical shelf flights are still pending.",2110)
source_frame("east","01179-Settled-exact-typed-shelf-receipt.jpg",
             "11-East-settled-typed-inventory","feedback_state",[0,0,1010,597],
             "East. Delivery is settled only after all shelf flights, with 60 displayed stone, 80 metal ore and one fuel can.",2146)
exact_prior(11, "12-Locked-B-pale-hostile-health-strip",
            "Actual locked Reference B at 00:28. Pale hostile, snow, timber boundary and local green overhead health strip.")
assert len(rows)==12

source_facts = read(a.sidecar/"Typed-c4-telemetry.json")
assert old["runtime"] == source_facts["runtime"] and old["project_tree"] == source_facts["project_tree"]
sidecar = copy(a.sidecar/"Typed-c4-telemetry.json","Evidence/Typed-c4-telemetry.json")
typed = copy(a.sidecar/"Model-visible-route-facts.md","Evidence/Model-visible-route-facts.md")
control = copy(a.sidecar/"Typed-c4-readback.md","Evidence/Typed-c4-readback.md")
ref = copy(prior/"Evidence/B-028.00.png","Evidence/B-028.00.png")
support = [
    {"path":str(typed.relative_to(root)),"kind":"text","category":"feedback_state",
     "description":"Exact current evidence scoped to separate named playback clocks and explicit validation counts.",
     "sha256":sha(typed)},
    {"path":str(sidecar.relative_to(root)),"kind":"archived_json","category":"source_provenance",
     "description":"Typed counts, named clock fields and exact route/source provenance for direct verification.",
     "sha256":sha(sidecar)},
    {"path":str(control.relative_to(root)),"kind":"archived_text","category":"source_provenance",
     "description":"Typed evidence readback for replay, with the source-checking script retained independently.",
     "sha256":sha(control)},
    {"path":str(ref.relative_to(root)),"kind":"archived_image","category":"reference_original",
     "description":"Exact original B sample retained for source custody.", "sha256":sha(ref)},
]
old["group"]="t09-c4-source-scoped-controls-geometry"
old["observed_scope"]=("Three different playback clocks stay separate. South wolf timing and continued mining, peaceful East mining "
                       "and return through open gate with real warehouse settlement, and an independently simulated adaptive layout fixture.")
old["frames"]=rows
old["supporting_items"]=support
p = root/"Review/C4-original-exhibit-selection.json"
p.write_text(json.dumps(old,indent=2,ensure_ascii=False)+chr(10))
