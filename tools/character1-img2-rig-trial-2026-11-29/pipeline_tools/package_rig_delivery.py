#!/usr/bin/env python3
"""Package this rig's data/evidence only; code remains in the recorded Git checkpoint."""
import argparse
from collections import Counter
from datetime import datetime, timezone
import gzip
import hashlib
import json
import os
from pathlib import Path
import re
import tempfile
import zipfile

ROOT = Path(__file__).resolve().parents[1]
TASK = "5965ad90f4e4"
V4_SHA = "0a164a31f353e4b249e9084e27100fb76e200b3a81396c9dd4c01f4c864d6f75"
SOURCE = {
    "repository": "ksolo21-web/HAVENLINE",
    "branch": "trial/world-one-expansion-2026-11-26",
    "commit": "fad3af0a45e94262737077ae513827b5042adb41",
    "path": "HavenlineLevel1/assets/characters/Character1Fresh.glb",
    "sha256": "639be377fe8d492370ff1e636ede6003f72b412addcdd769776f20c485b3b5e4",
    "bundled": False,
}
SHM_FOLDERS = [
    "v4-grounded-transitions", "v4-bends", "v4-baseline-context", "v4-transitions",
    "v4-temporal", "v4-additional", "adapted-v4-review", "v3-new-run-witnesses",
    "v3-additional", "v3-transitions", "v3-pbr", "v3-temporal", "adapted-v3-review",
    "v2-residual", "v2-witnesses", "final-low", "final-temporal", "final-witnesses",
    "final-pbr", "adapted-final-review", "retarget-review",
]
DATA_SUFFIXES = {".json", ".jpg", ".jpeg", ".mp4", ".png", ".npz", ".gz"}
CODE_SUFFIXES = {".py", ".pyc", ".c", ".cpp", ".h", ".hpp", ".js", ".ts", ".sh", ".so", ".a", ".o", ".dll", ".dylib", ".exe", ".wasm", ".tar", ".zip"}
PRIVATE_NAME = re.compile(r"(^|[._-])(credentials?|secrets?|sessions?|cookies?|receipts?|passwords?|tokens?|api[_-]?key)([._-]|$)", re.I)
NUMERIC_FRAME = re.compile(r"^(?:(?:full[_-]?)?frame[_-]?)?\d+$", re.I)
POSE_ARCHIVE_NAMES = {"candidate_surface_120hz.npz", "poses_float64_120hz.npz"}
PRIVATE_CONTENT = re.compile(
    rb"[?&](?:x-amz-[^=&\s]+|x-goog-signature|signature|sig|access_token|token|api_key|key-pair-id)="
    rb"|[\"'](?:api[_-]?key|access[_-]?token|refresh[_-]?token|authorization|password|client[_-]?secret)[\"']\s*[:=]\s*[\"'][^\"']+",
    re.I,
)


def digest(path):
    h = hashlib.sha256()
    with path.open("rb") as stream:
        for block in iter(lambda: stream.read(4 * 1024 * 1024), b""):
            h.update(block)
    return h.hexdigest()


def inside(path, roots):
    return any(path == root or root in path.parents for root in roots)


def private_name(path):
    return any(part.startswith(".private") or PRIVATE_NAME.search(part) for part in path.parts)


def sensitive_text(path):
    if path.suffix.lower() not in {".json", ".md", ".gz"}:
        return False
    opener = gzip.open if path.suffix.lower() == ".gz" else open
    with opener(path, "rb") as stream:
        tail = b""
        for block in iter(lambda: stream.read(1024 * 1024), b""):
            if PRIVATE_CONTENT.search(tail + block):
                return True
            tail = block[-4096:]
    return False


def prepare(args):
    roots = [
        (ROOT / "delivery", "delivery"),
        (ROOT / "evidence", "evidence/local"),
        (ROOT / "critic_evidence", "evidence/critic"),
        (Path("/tmp/havenline-rig-current-evidence"), "evidence/current"),
    ]
    roots += [(Path("/dev/shm") / (TASK + "-" + suffix), "evidence/reviews/" + suffix) for suffix in SHM_FOLDERS]
    raw = ROOT / "meshy_output/havenline-character-copy/raw_meshy"
    allowed = [p.resolve() for p, _ in roots if p.is_dir()] + [raw.resolve()]
    files, seen_files, seen_dirs, omitted = [], set(), set(), Counter()
    incomplete_compressed = []
    optional_pose_arrays, omitted_pose_paths = [], set()
    review_manifest_path = ROOT / "critic_evidence/adapted-v4-review-evidence-manifest.json"
    required_evidence = json.loads(review_manifest_path.read_text()) if review_manifest_path.is_file() else None
    required_paths = {Path(row.get("resolved_path", row["path"])).resolve() for row in required_evidence["files"]} if required_evidence else set()

    def add(path, archive_name, required=False, asset=False):
        if not path.is_file():
            if required:
                raise FileNotFoundError(path)
            return
        real = path.resolve(strict=True)
        if not inside(real, allowed):
            if required:
                raise ValueError("Required file is outside the task's known evidence roots")
            omitted["outside_known_roots"] += 1
            return
        if private_name(path) or private_name(real):
            if required:
                raise ValueError("Required file has an excluded private/session/receipt name")
            omitted["private_name"] += 1
            return
        if any(s.lower() in CODE_SUFFIXES for s in path.suffixes):
            omitted["code_or_compiled_file"] += 1
            return
        if required_evidence is not None and path.name in POSE_ARCHIVE_NAMES and real not in required_paths:
            if real not in omitted_pose_paths:
                omitted_pose_paths.add(real)
                omitted["reproducible_intermediate_pose_arrays"] += 1
                optional_pose_arrays.append({"path": archive_name, "bytes": real.stat().st_size, "sha256": digest(real), "reason": "Reproducible intermediate pose array; not a direct entry in the final critic evidence manifest", "localFileRetained": True})
            return
        if not asset:
            suffix = path.suffix.lower()
            review_md = suffix == ".md" and (required or re.search(r"review|verdict|ledger|acceptance", path.stem, re.I))
            if suffix not in DATA_SUFFIXES and not review_md:
                omitted["unselected_extension"] += 1
                return
            if suffix == ".png" and NUMERIC_FRAME.fullmatch(path.stem):
                omitted["numeric_full_frame_png"] += 1
                return
        try:
            sensitive = sensitive_text(real)
        except (EOFError, gzip.BadGzipFile):
            if required:
                raise ValueError("Required compressed evidence is incomplete")
            omitted["incomplete_historical_gzip"] += 1
            incomplete_compressed.append(archive_name)
            return
        if sensitive:
            if required:
                raise ValueError("Selected review contains excluded credential or signed-URL metadata; supply its public report")
            omitted["credential_or_signed_url_content"] += 1
            return
        if real in seen_files:
            omitted["duplicate_resolved_file"] += 1
            return
        seen_files.add(real)
        files.append((real, archive_name))

    review = None
    declared = args.review_status or "PENDING_REVIEW"
    if args.review:
        chosen = args.review.resolve(strict=True)
        add(chosen, "review/" + chosen.name, required=True)
        for suffix in (".json", ".md"):
            companion = chosen.with_suffix(suffix)
            if companion != chosen and companion.is_file():
                add(companion, "review/" + companion.name, required=True)
        review = {"file": "review/" + chosen.name, "sha256": digest(chosen)}
        if chosen.suffix.lower() == ".json":
            report = json.loads(chosen.read_text())
            if isinstance(report.get("candidate"), dict) and report["candidate"].get("sha256") not in (None, V4_SHA):
                raise ValueError("Selected review belongs to a different frozen candidate")
            for key in ("decision", "status", "approval", "verdict", "quality_status"):
                if isinstance(report.get(key), str):
                    review["declaredStatusField"] = key
                    review["declaredStatus"] = report[key]
                    if not args.review_status:
                        declared = report[key]
                    break
            review["declaredScores"] = {k: report[k] for k in ("score", "motion_score", "design_preservation_score", "required_motion_score") if k in report}
            review["scope"] = report.get("scope")
    elif args.review_status:
        raise ValueError("--review-status requires the corresponding --review document")

    delivery = ROOT / "delivery"
    glbs = sorted(delivery.glob("*.glb"))
    videos = sorted(delivery.glob("*.mp4"))
    previews = sorted(delivery.glob("*.png"))
    if not glbs or not videos or not previews:
        raise ValueError("Delivery requires GLB files, a review MP4 and a preview PNG")
    if not any(digest(p) == V4_SHA for p in glbs):
        raise ValueError("Delivery does not contain the exact frozen v4 GLB")
    for p in glbs + videos + previews:
        add(p, "delivery/" + p.name, required=True, asset=True)
    for name in ("rigged_character.glb", "walking_glb.glb", "running_glb.glb", "rigged_character.fbx"):
        add(raw / name, "raw_meshy/" + name, required=True, asset=True)

    for folder, prefix in roots:
        if not folder.is_dir():
            continue
        stack = [(folder, Path(prefix))]
        while stack:
            logical, archive_path = stack.pop()
            try:
                real = logical.resolve(strict=True)
            except (OSError, RuntimeError):
                omitted["broken_or_cyclic_link"] += 1
                continue
            if not inside(real, allowed) or private_name(logical) or private_name(real):
                omitted["excluded_directory_or_link"] += 1
                continue
            if logical.is_dir():
                if real in seen_dirs:
                    continue
                seen_dirs.add(real)
                stack.extend((child, archive_path / child.name) for child in sorted(logical.iterdir(), reverse=True))
            else:
                add(logical, archive_path.as_posix())

    checkpoint_path = args.code_checkpoint or ROOT / "evidence/git-checkpoint.json"
    checkpoint = json.loads(checkpoint_path.read_text())
    if not re.fullmatch(r"[0-9a-f]{40}", checkpoint.get("head", "")):
        raise ValueError("Code checkpoint must record its exact 40-character Git head")
    code = {k: checkpoint[k] for k in ("repository", "branch", "head", "tree", "base_revision", "scope", "quality_status") if k in checkpoint}
    code["recordSha256"] = digest(checkpoint_path)
    index = {"schemaVersion": 1, "createdUtc": datetime.now(timezone.utc).isoformat(), "packageStatus": declared, "selectedReview": review, "source": SOURCE, "codeCheckpoint": code, "packagerSha256": digest(Path(__file__)), "scope": "Data and evidence for the frozen standalone v4 copy; code remains in Git. No engine integration or fresh-auto-rig approval is inferred.", "frozenCandidateSha256": V4_SHA, "exclusions": dict(omitted), "selectionRules": ["Original source GLB omitted; immutable Git identity recorded", "Only explicit task evidence roots; links outside those roots excluded", "Resolved files deduplicated", "Private/session/credential/receipt files, code and compiled libraries excluded", "Signed URL/credential-bearing text excluded", "Numeric full-frame PNG sequences excluded; named sheets, stills and complete-cycle videos retained", "Replay-check directory excluded", "Historic rejected evidence retains its original status; selected review supplies the package status"], "files": []}
    index["incompleteHistoricalCompressedEvidenceOmitted"] = incomplete_compressed
    index["reproducibleIntermediatePoseArraysOmitted"] = optional_pose_arrays
    index["selectionRules"].append("Optional generated pose NPZ archives omitted only when absent from the final critic manifest; local arrays retained and original hashes recorded")
    if required_evidence is not None:
        external_code = [row for row in required_evidence["files"] if any(s.lower() in CODE_SUFFIXES for s in Path(row["path"]).suffixes)]
        required_data = [row for row in required_evidence["files"] if row not in external_code]
        missing = [row["path"] for row in required_data if Path(row.get("resolved_path", row["path"])).resolve() not in seen_files]
        if missing:
            raise ValueError("Required final review evidence would be missing: " + json.dumps(missing))
        index["requiredFinalReviewEvidence"] = {"references": len(required_evidence["files"]), "dataFilesSelected": len(required_data), "allRequiredDataSelected": True, "codeAndCompiledReferencesExcludedFromDataZip": external_code, "codeReferenceDisposition": "Code remains in the Git checkpoint; compiled libraries are rebuilt from the recorded sources, not bundled", "manifestSha256": digest(review_manifest_path)}
    return sorted(files, key=lambda item: item[1]), index


def package(args):
    files, index = prepare(args)
    if args.dry_run:
        print(json.dumps({"dryRun": True, "files": len(files), "inputBytes": sum(p.stat().st_size for p, _ in files), "packageStatus": index["packageStatus"], "excluded": index["exclusions"], "omittedPoseArrayBytes": sum(row["bytes"] for row in index["reproducibleIntermediatePoseArraysOmitted"]), "requiredReviewData": index.get("requiredFinalReviewEvidence", {}).get("dataFilesSelected"), "allRequiredReviewDataSelected": index.get("requiredFinalReviewEvidence", {}).get("allRequiredDataSelected"), "codeHead": index["codeCheckpoint"]["head"]}, indent=2))
        return
    args.out.parent.mkdir(parents=True, exist_ok=True)
    handle, temporary = tempfile.mkstemp(prefix=args.out.name + ".", suffix=".partial", dir=args.out.parent)
    os.close(handle)
    temporary = Path(temporary)
    try:
        with zipfile.ZipFile(temporary, "w", compression=zipfile.ZIP_DEFLATED, compresslevel=6, allowZip64=True) as archive:
            for number, (path, name) in enumerate(files, 1):
                before = path.stat()
                h, size = hashlib.sha256(), 0
                info = zipfile.ZipInfo(name)
                info.external_attr = 0o644 << 16
                info.compress_type = zipfile.ZIP_STORED if path.suffix.lower() in {".png", ".jpg", ".jpeg", ".mp4", ".npz", ".gz"} else zipfile.ZIP_DEFLATED
                with path.open("rb") as source, archive.open(info, "w", force_zip64=True) as output:
                    for block in iter(lambda: source.read(4 * 1024 * 1024), b""):
                        output.write(block)
                        h.update(block)
                        size += len(block)
                after = path.stat()
                if (before.st_size, before.st_mtime_ns) != (after.st_size, after.st_mtime_ns) or size != before.st_size:
                    raise RuntimeError("An evidence file changed while packaging: " + name)
                index["files"].append({"path": name, "bytes": size, "sha256": h.hexdigest()})
                if number % 100 == 0:
                    print(f"Archived {number}/{len(files)} payload files", flush=True)
            index_bytes = (json.dumps(index, indent=2, allow_nan=False) + "\n").encode()
            archive.writestr("INDEX.json", index_bytes)
        with zipfile.ZipFile(temporary, "r") as archive:
            failed = archive.testzip()
            if failed:
                raise RuntimeError("ZIP CRC failed: " + failed)
        archive_hash = digest(temporary)
        os.replace(temporary, args.out)
        args.out.with_suffix(args.out.suffix + ".sha256").write_text(archive_hash + "  " + args.out.name + "\n")
        print(json.dumps({"archive": str(args.out), "bytes": args.out.stat().st_size, "sha256": archive_hash, "indexSha256": hashlib.sha256(index_bytes).hexdigest(), "payloadFiles": len(files), "crcVerified": True, "packageStatus": index["packageStatus"]}, indent=2))
    finally:
        temporary.unlink(missing_ok=True)


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--out", type=Path, default=Path("/tmp/havenline-rig-delivery/Havenline-Character1-Rig-Evidence.zip"), help="Destination ZIP; an atomic replacement is made only after CRC verification")
    parser.add_argument("--review", type=Path, help="Exact final JSON/Markdown review to include; no supplied status means pending")
    parser.add_argument("--review-status", help="Optional explicit status from a supplied review; no score is invented")
    parser.add_argument("--code-checkpoint", type=Path, help="Git checkpoint JSON; defaults to evidence/git-checkpoint.json")
    parser.add_argument("--dry-run", action="store_true", help="Verify selection and show size/count without creating a ZIP")
    package(parser.parse_args())
