"""Bind two contiguous current native gameplay attack intervals and controller movement."""
import gzip
import hashlib
import json
from math import dist
from pathlib import Path
import subprocess

root=Path(__file__).resolve().parent
evidence=Path("/dev/shm/t09-independent-3083f56e/Evidence/south")
source=evidence/"South-forest-to-warehouse.mp4"
commit="3083f56e7a578038b0fa2c36a3ba404a65e930dd"
with gzip.open(evidence/"Every-render-interval.json.gz","rt") as infile:
    run=json.load(infile)
inputs=json.loads((evidence/"Native-inputs.json").read_bytes())["events"]
identity=json.loads((evidence/"AV-and-native-originals.json").read_bytes())
origin=run["first_frame"]+1
assert origin==107 and identity["source"]["commit"]==commit
hz=60
fps=30
audio_rate=48000

def digest(path):
    with path.open("rb") as f:
        return hashlib.file_digest(f,"sha256").hexdigest()

def wolf(row):
    return next(w for w in row["local_warnings"] if w["id"]==854)

def data(r):
    w=wolf(r)
    return {"tick":r["tick"],"native_frame":r["movie_process"],"playback_frame":r["movie_process"]-origin,
            "actor_hp":r["hp"],"actor_position_m":r["position"],"wolf_phase":w["state"],
            "local_shape":w["mark"],"bite_landed":w["bite_landed"],"hud_warning":r["warning"],
            "hud_defending":r["objective"],"damage_text":r["damage_text"]}

def render_hashes(path, first=None, last=None):
    cmd=["ffmpeg","-v","error","-threads","1","-filter_threads","1","-i",str(path),"-map","0:v:0"]
    if first is not None:
        cmd+=["-vf",f"trim=start_frame={first}:end_frame={last},format=rgb24"]
    else:
        cmd+=["-vf","format=rgb24"]
    cmd+=["-pix_fmt","rgb24","-f","framemd5","-"]
    text=subprocess.check_output(cmd,text=True)
    return [row.split(",")[-1].strip() for row in text.splitlines() if not row.startswith("#")]

def audio_digest(path, first=None, last=None):
    cmd=["ffmpeg","-v","error","-threads","1","-i",str(path),"-map","0:a:0"]
    if first is not None:
        cmd+=["-af",f"atrim=start_sample={first}:end_sample={last}"]
    cmd+=["-ac","2","-ar",str(audio_rate),"-f","s16le","-"]
    return hashlib.sha256(subprocess.check_output(cmd)).hexdigest()

def clip(label, first_original, end_original_exclusive):
    first=first_original-origin
    end=end_original_exclusive-origin
    assert 0<=first<end<identity["contiguous_kept_frames"]
    start_sample=first*audio_rate//fps
    end_sample=end*audio_rate//fps
    assert start_sample*fps==first*audio_rate and end_sample*fps==end*audio_rate
    target=root/(label+".mkv")
    filters=(f"[0:v]trim=start_frame={first}:end_frame={end},setpts=PTS-STARTPTS[v];"
             f"[0:a]atrim=start_sample={start_sample}:end_sample={end_sample},asetpts=PTS-STARTPTS[a]")
    if not target.exists():
        subprocess.run(["ffmpeg","-v","error","-threads","1","-filter_complex_threads","1",
            "-i",str(source),"-filter_complex",filters,"-map","[v]","-map","[a]",
            "-threads","1","-c:v","ffv1","-level","3","-pix_fmt","bgr0","-c:a","pcm_s16le",str(target)],
            check=True)
    decoded=render_hashes(target)
    assert len(decoded)==end-first and render_hashes(source,first,end)==decoded
    audio=audio_digest(target)
    assert audio==audio_digest(source,start_sample,end_sample)
    return {"path":target.name,"sha256":digest(target),
            "native_frame_range_inclusive":[first_original,end_original_exclusive-1],
            "source_playback_frame_range_inclusive":[first,end-1],
            "source_start_seconds":first/fps,"source_end_seconds_exclusive":end/fps,
            "consecutive_frames":end-first,"decoded_source_frame_hashes":decoded,"identical_decoded_stereo_sha256":audio,
            "retained_audio_samples_each_channel":end_sample-start_sample}

samples={row["tick"]:row for row in run["samples"] if row["tick"]<=260}
all_events=run["source_impact_timeline"]
brace=[row for row in all_events if row["record"]["event"]=="wolf_brace"]
lunges=[row for row in all_events if row["record"]["event"]=="enemy_attack"]
hurt=[row for row in all_events if row["record"]["event"]=="player_hurt"]
cases={}
for name,first,end,expected_loss,expected_key,clip_first,clip_end in (
    ("Warning-through-missed-bite",12,60,0,12,111,145),
    ("Warning-through-landed-bite",124,172,4,123,163,201),
):
    step=[samples[n] for n in range(first,end+1,2)]
    assert all(wolf(r)["target"]=="player" for r in step)
    assert step[0]["hp"]-step[-1]["hp"]==expected_loss
    onset=next(row for row in brace if row["tick"]==expected_key)
    lunge=next(row for row in lunges if onset["tick"] < row["tick"] < end)
    after=next(row for row in step if wolf(row)["state"]=="recover")
    warn_prefix=[]
    for row in step:
        if wolf(row)["mark"]!=2:
            break
        warn_prefix.append(row)
    next_sample=samples[warn_prefix[-1]["tick"]+2]
    assert warn_prefix and wolf(next_sample)["mark"]==1
    strike=next((r for r in hurt if onset["tick"] < r["tick"] <= end),None)
    assert (strike is None)==(expected_loss==0)
    assert not expected_loss or wolf(samples[strike["tick"]])["bite_landed"]
    raw=[event for event in inputs if first<=event["local_tick"]<=end]
    assert raw and all(e.get("pointer")==0 and e["class"] in
                       {"InputEventScreenTouch","InputEventScreenDrag"} for e in raw)
    walk=sum(dist(a["position"],b["position"]) for a,b in zip(step,step[1:]))
    alert_distance=dist(step[0]["position"],step[-1]["position"])
    before_actual=samples[next_sample["tick"]-2]
    cases[name]={"wolf_actor_id":854,"first_simulation_brace":onset,"simulation_launch":lunge,
                  "duration_brace_to_launch_ticks":lunge["tick"]-onset["tick"],
                  "duration_brace_to_launch_seconds":(lunge["tick"]-onset["tick"])/hz,
                  "first_displayed_warning":data(step[0]),"last_contiguous_strike_sample":data(before_actual),
                  "first_sample_with_strike_shape_cleared":data(next_sample),"first_recovery_sample":data(after),
                  "actual_player_hurt":strike,"player_hp_before_after":[step[0]["hp"],step[-1]["hp"]],
                  "same_successful_bite_warning_to_hit_ticks":strike["tick"]-onset["tick"] if strike else None,
                  "same_successful_bite_warning_to_hit_seconds":(strike["tick"]-onset["tick"])/hz if strike else None,
                  "native_sample_stride_physics_ticks":2,"actor_travel_m":round(walk,4),
                  "actor_end_to_end_displacement_m":round(alert_distance,4),"actual_world_joystick_event_count":len(raw),
                  "input_pointer_indices":sorted(set(e["pointer"] for e in raw)),
                  "verified_samples":list(map(data,step)),"bound_unchanged_motion_clip":clip(name,clip_first,clip_end)}
    print(name,f'{round(walk,3)}m path',len(raw),'one-stick inputs',
          'HP',step[0]["hp"],step[-1]["hp"],'brace',onset["tick"],'lunge',lunge["tick"],
          'first cleared sample',next_sample["tick"],"hit",strike["tick"] if strike else None)

source_hash=digest(source)
assert source_hash==identity["mp4_sha256"]
doc={"runtime":commit,"project_tree":identity["source"]["project_tree"],"whole_normal_playback_source":str(source),
     "whole_normal_playback_sha256":source_hash,"first_source_native_frame":origin,"physics_ticks_per_second":hz,
     "video_frames_per_second":fps,
     "scope":"Each exact-source excerpt has unbroken frame order and decoded video/audio identity. Tick numbers are elapsed sample ordinals. No quality score is supplied.",
     "same_wolf_two_attack_attempts":cases}
(root/"Exact-attack-chronology.json").write_text(json.dumps(doc,indent=2,ensure_ascii=False)+"\n")
