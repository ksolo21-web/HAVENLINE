#!/usr/bin/env python3
"""Inventory-only checkpoint03 preparation. Never snapshots, zips or uploads."""
from collections import defaultdict
import argparse
from datetime import datetime, timezone
import gzip
import hashlib
import json
from pathlib import Path
import re
import struct

ROOT = Path(__file__).resolve().parents[1]
DEST = ROOT / 'deliverables'
DRAFT = DEST / 'repair-checkpoint-03-draft'
EXTENSIONS = {'.json', '.md', '.npz', '.png', '.jpg', '.jpeg', '.mp4', '.gif', '.webm', '.svg', '.csv', '.gz'}
F = 'evidence/rig_v05/functional_thumb_opposition/'
EXACT = {
    'source/01a011c7-d13a-74a3-aff4-45e8890012d9.glb': 'a856ed67ed2244cce93b683efd9096f5d6323d45718c6a0df68b5c166ec83634',
    'local_rig/hand_repair_candidate_v02.glb': 'fb5ad2c0146b768908c5829c7520c8eba19f11bdf00afe0f31b463f0fef85929',
    'local_rig/character1-slender-rig-v05.glb': '52898b634f51a273c98962fef30e7dfc6099b4b64e40ce1ab7eb697cd67bc838',
    'local_rig/character1-slender-body-trial-v06.glb': 'c7b0a9d3aeeb397cbc3ca3cc259523a9e762bde6a59491da4b75e71fcea910a8',
    'local_rig/character1-slender-rig-v07.glb': '7b3f2a76b1a203133c0ef8a2d7bc978851c294c363c5781c4f6b5a6a3c72a61f',
    'evidence/rig_v05/continuous_hip_field_v02/weights.npz': 'fd727a8b6a470cc0315e85de06e17a1e83f730fd3bc756729995d5b3bd5ae8ad',
    'evidence/rig_v05/arm_midbend_fit_v02/weights.npz': '9c0e43ff2a07c4276e92f92a590064e71728a60dd7b71f4e0f83d708ecf3de8c',
    'evidence/rig_v05/moderate_run_fit/trial_02/motion-keys.npz': 'c0eb8731936c9bc3c7dfa70f69dc4b0176e91db0314af5cdb30fb2b2cd703c9f',
    'evidence/rig_v05/moderate_run_fit/trial_01_continuous_hip/deep_knee_probe/motion-keys.npz': '9210f0797c8a70dc853ff64f9ef42b35cb1d9fa5b8f4574571986585e914721e',
    F + 'integration_hand_mcp_v03/hand_weights_overlay.npz': '8f26bbd659c5d36675b7f27ec0c3776a03e498c56efa075fbfe2cda41ebeb2d3',
    F + 'integration_hand_mcp_v03/helper_contract.json': '93c5f0bbb4233ba6ce2e0a2723af5a2ed558503082017d4948475e3e683e6fee',
    F + 'integration_hand_mcp_v03/report.json': '2f19851509b2db4de8878affd6943a8c34c6afd50df7b615703f6866fd77ddd8',
    F + 'hand_ranges_keys_v01/motion-keys.npz': '5b60a2d10eb36dd66dd2f743aa072585ce69016bcd78600325f7a905263c0a5b',
    'critic_evidence/rig_v06/Independent-V06-Body-Review.md': 'f40e7a38ba964afd412ab4d3052936b0a9d809ba2367e50b4580e9b410213d2e',
    'critic_evidence/rig_v06/whole-rig-ledger.json': 'de6b1e6f065ec362fe33da19c78fa9b8403b473a3cd81076f56161288ec1294f',
    'critic_evidence/rig_v06/review-checkpoint.json': 'cdaffaf75ccf5b52eab753d09be7f097087e11a47e21b7a089a1c54666cbeba5',
}


def sha(data):
    return hashlib.sha256(data).hexdigest()


def write(path, value):
    path.parent.mkdir(parents=True, exist_ok=True)
    path.write_text(json.dumps(value, indent=2, allow_nan=False) + '\n')


def safe_file(path):
    rel = path.relative_to(ROOT)
    return (path.is_file() and not path.is_symlink() and path.suffix.lower() in EXTENSIONS
            and not any(part in {'__pycache__', 'candidate_b', 'node_modules', '.git'} for part in rel.parts)
            and '.partial.' not in path.name
            and path.name not in {'scratch.png', 'mesh-payload.json', 'mesh-manifest.json'})


def stable_bytes(path):
    before = path.stat()
    data = path.read_bytes()
    after = path.stat()
    signature = lambda s: (s.st_ino, s.st_size, s.st_mtime_ns)
    if signature(before) != signature(after) or len(data) != after.st_size:
        raise RuntimeError('Changing inventory file; do not freeze: ' + str(path.relative_to(ROOT)))
    if path.suffix in {'.json', '.md', '.svg', '.csv'} or path.name.endswith('.json.gz'):
        if path.read_bytes() != data:
            raise RuntimeError('Changing textual inventory file: ' + str(path.relative_to(ROOT)))
    if path.suffix == '.json':
        json.loads(data)
    elif path.name.endswith('.json.gz'):
        json.loads(gzip.decompress(data))
    return data, after


def privacy_check(path, data):
    text = None
    if path.suffix in {'.json', '.md', '.svg', '.csv'}:
        text = data.decode('utf-8')
    elif path.name.endswith('.json.gz'):
        text = gzip.decompress(data).decode('utf-8')
    elif path.suffix == '.glb':
        length = struct.unpack_from('<I', data, 12)[0]
        text = data[20:20 + length].decode('utf-8')
    if text is None:
        return
    patterns = [r'https?://[^\s"<>]*(?:X-Amz-|[?&](?:token|sig|signature|se|sv|st|key)=)',
                r'https?://[^\s"<>]*git\.chatgpt-team\.site',
                r'Bearer\s+[A-Za-z0-9_\-.]{16,}', r'\b(?:sk_live_|ghp_|github_pat_)[A-Za-z0-9_]{12,}']
    if any(re.search(pattern, text, re.I) for pattern in patterns):
        raise RuntimeError('Private material requires exclusion; value not printed: ' + str(path.relative_to(ROOT)))
    if path.suffix == '.json':
        value = json.loads(text)
        if isinstance(value, list) and value and isinstance(value[0], dict) and {'content', 'path'} <= value[0].keys():
            raise RuntimeError('Code bundle is excluded from the data archive: ' + str(path.relative_to(ROOT)))


def inventory(git_receipt='evidence/setup/repair05-code-checkpoint.json'):
    selected = {}
    def one(rel, group, required=True):
        path = ROOT / rel
        if not path.is_file():
            if required:
                raise FileNotFoundError(path)
            return
        if path.is_symlink():
            raise RuntimeError('Symlink is not a stable input: ' + rel)
        selected[str(path.relative_to(ROOT))] = group
    def tree(rel, group, arrays=False, png=False, predicate=None):
        folder = ROOT / rel
        if not folder.is_dir():
            raise FileNotFoundError(folder)
        for path in sorted(folder.rglob('*')):
            if (safe_file(path) and (arrays or path.suffix != '.npz')
                    and (png or path.suffix != '.png')
                    and (predicate is None or predicate(path))):
                one(str(path.relative_to(ROOT)), group)

    for rel in EXACT:
        one(rel, 'authoritative-assets-and-inputs')
    for name in ['hand_repair_candidate_v02.repair-integrity.json', 'hand_repair_candidate_v02.repair-face-map.npz',
                 'hand_repair_append_arrays_v02.npz', 'hand_repair_scope_v02.json',
                 'character1-slender-rig-v05.export.json', 'character1-slender-body-trial-v06.export.json',
                 'character1-slender-rig-v07.export.json']:
        one('local_rig/' + name, 'repair-and-export-provenance')
    for folder in ['repaired_rig_v03_correctives', 'combined_body_trial_v06', 'combined_rig_v07']:
        tree('local_rig/' + folder, 'frozen-rig-reproduction-payloads', arrays=True)
    for name in ['rig.json', 'semantics.json', 'bind_mesh.npz', 'heat_weights_dense.npz', 'weights.npz', 'bind-report.json']:
        one('local_rig/body_trial/' + name, 'original-source-heat-basis')
    tree('evidence/anatomy_fit', 'source-anatomy', arrays=True, png=True)
    tree('previews/candidate_a', 'actual-selected-source-views', png=True)
    one('source_identity/candidate_a/geometry-identity.json', 'source-anatomy')
    for name in ['source-binding.json', 'source-preflight-review.json', 'Source-Preflight-Independent-Review.md',
                 'independent-bridge-check.json', 'Hand-Repair-Gate-Independent-Review.md',
                 'review-requirements.json', 'hand-repair-acceptance.json']:
        one('critic_evidence/' + name, 'requirements-and-source-review')
    tree('evidence/hand_repair/v02', 'static-hand-repair-evidence', png=True)
    tree('evidence/rig_v05/parity', 'rejected-v05-preservation-proof')
    for version in ['v02b', 'v02c', 'thumb_branch_v02d']:
        tree('evidence/hand_weights/' + version, 'hand-ownership-inputs', arrays=True)
    for folder in ['thumb_anatomy_diagnosis', 'thumb_branch_field_fit', 'thumb_corrected_cmc_halfangle']:
        tree('evidence/rig_v05/' + folder, 'anatomical-hand-replay-inputs', arrays=True)
    one('evidence/rig_v05/thumb_weight_fit/proposal-0.5-0.95-0.npz', 'anatomical-hand-replay-inputs')
    for name in ['mandatory-thumb-retest-witnesses.json', 'report.json', 'THUMB_FIT_CHECKPOINT.md']:
        one('evidence/rig_v05/thumb_motion_fit/' + name, 'mandatory-hand-witnesses')
    tree('evidence/rig_v05/digit_longitudinal_fit/R_ring_linear_040_024_core', 'right-ring-40-24-input', arrays=True)
    for folder in ['integration_hand_base_v02', 'integration_hand_mcp_v03']:
        tree(F + folder, 'frozen-hand-integration-inputs', arrays=True)
    for folder in ['endpoints_v02', 'relaxed_fist_exposed_surface', 'little_side_opposition_v02']:
        tree(F + folder, 'authoritative-hand-endpoints-with-TRS', arrays=True)
    for folder in ['thumb_cmc_spherical_diagnosis']:
        tree('evidence/rig_v05/' + folder, 'selected-hand-causal-evidence')
    for folder in ['root_cap_audit', 'index_cmc_screen', 'index_curvature_refit', 'left_index_dip_volume',
                   'relaxed_fist_endpoint', 'functional_proposal_views', 'pip_v02_contact_retest',
                   'staged_paths_pip_v02', 'staged_little_paths_v02']:
        tree(F + folder, 'hand-functional-and-path-diagnostics')
    for folder in ['sampled_cmc/samples_5', 'index_dip_sampled_support/samples_3',
                   'finger_pip_volume/v02', 'web_activation/v02', 'finger_mcp_volume/v03_exact_packing']:
        tree(F + folder, 'hand-helper-and-causal-reports')
    for rel in ['sampled_cmc/samples_5/hand_weights_overlay.npz',
                'index_dip_sampled_support/samples_3/hand_weights_overlay.npz',
                'finger_pip_volume/v02/half_angle/hand_weights_overlay.npz',
                'web_activation/v02/diagnostic_weights.npz',
                'finger_mcp_volume/v03_exact_packing/diagnostic_weights.npz']:
        one(F + rel, 'hand-helper-replay-inputs')
    tree(F + 'hand_ranges_keys_v01/full_cycle_views_envelope_pip_v02', 'complete-hand-wrist-envelope-captures')
    for name in ['motion-keys.npz', 'report.json']:
        one(F + 'hand_ranges_keys_v01/' + name, 'selected-hand-motion-keys')
    for name in ['CURRENT_HAND_CHECKPOINT.json', 'CURRENT_HAND_CHECKPOINT.md']:
        one(F + name, 'historical-hand-author-checkpoint')
    # Follow the frozen final hand handoff's explicit data dependencies only.
    # Code is referenced separately, never embedded in the archive.
    hand_report = json.loads((ROOT / (F + 'integration_hand_mcp_v03/report.json')).read_text())
    code_dependencies = {}
    for rel, expected in hand_report['inputs'].items():
        if Path(rel).suffix in {'.py', '.cpp', '.js', '.ts', '.sh'}:
            code_dependencies[rel] = expected
        else:
            one(rel, 'hand-contract-required-dependencies')
            EXACT[rel] = expected

    tree('evidence/rig_v05/continuous_hip_field_v02', 'selected-hip-v02-reports')
    tree('evidence/rig_v05/arm_midbend_fit_v02', 'selected-arm-v02-reports')
    one('evidence/rig_v05/arm_midbend_fit_v02/unpacked-field.npz', 'selected-arm-v02-inputs')
    for rel in ['evidence/rig_v05/continuous_hip_field/weights.npz', 'evidence/rig_v05/continuous_hip_field/report.json',
                'evidence/rig_v05/run_posture_fit/combined-virtual-weights.npz']:
        one(rel, 'older-preview-replay-dependencies')
    tree('evidence/rig_v05/moderate_run_fit/trial_02', 'selected-run02-actual-captures-and-reports')
    for name in ['motion-keys.npz', 'pelvis-fit.npz', 'actual-sole-roll-fit.npz', 'forward-contact-tracks.npz']:
        one('evidence/rig_v05/moderate_run_fit/trial_02/' + name, 'selected-run02-replay-inputs')
    one('evidence/rig_v05/moderate_run_fit/trial_02_spec.json', 'selected-run02-replay-inputs')
    for version in ['trial_01', 'trial_01_continuous_hip']:
        for p in (ROOT / 'evidence/rig_v05/moderate_run_fit' / version).iterdir():
            if safe_file(p) and p.suffix != '.png' and p.name not in {'actual-material-contact.npz', 'forward-contact-tracks.npz'}:
                one(str(p.relative_to(ROOT)), 'prior-component-preview-replay-inputs')
    tree('evidence/rig_v05/moderate_run_fit/trial_01_continuous_hip/deep_knee_probe', 'preserved-deep-knee-input-and-evidence')
    for folder in ['continuous_hip_v02_review', 'moderate_run_trial_02', 'arm_midbend_v02_review',
                   'index_cap_residual_review', 'pip_volume_review', 'mcp_web_v03_component_review', 'root_web_review']:
        tree('critic_evidence/rig_v05/' + folder, 'independent-component-reviews-and-sheets')
    # A few original-resolution focus examples accompany all actual review sheets.
    focus_files = sorted((ROOT / 'critic_evidence/rig_v05/arm_midbend_v02_review').rglob('*.png'))
    for p in focus_files[:3]:
        one(str(p.relative_to(ROOT)), 'selected-full-resolution-component-closeups')
    for name in ['whole-rig-ledger.json', 'Independent-V05-Review.md', 'review-checkpoint.json']:
        one('critic_evidence/rig_v05/' + name, 'rejected-baseline-review', required=False)
    for folder in ['numerics', 'transitions']:
        tree('evidence/rig_v05/' + folder, 'rejected-baseline-diagnostics')

    tree('evidence/rig_v06', 'complete-v06-numeric-and-builder-evidence')
    one('evidence/rig_v06/dense_body_scan/geometry-basis.npz', 'complete-v06-numeric-and-builder-evidence')
    tree('critic_evidence/rig_v06', 'complete-v06-independent-actual-review')
    for folder in ['evidence/combined_builder_setup', 'evidence/combined_builder_ring_contract/v01',
                   'evidence/combined_builder_mcp_contract/v01']:
        tree(folder, 'combined-builder-mechanical-reports')
    # Completed v07 capture/numerical evidence is stable. Failed attribute
    # controls are retained; the new posed geometry experiment stays outside.
    for name in ['combined-inputs.json', 'Candidate-Scope-Erratum.json', 'export-mechanics.json', 'body-v06-equivalence.json']:
        one('evidence/rig_v07/' + name, 'v07-frozen-inputs-and-completed-mechanics')
    tree('evidence/rig_v07/img2_export_parity', 'v07-frozen-inputs-and-completed-mechanics')
    tree('evidence/rig_v07/dense_full_scan', 'complete-v07-all-clips-numerics', arrays=True)
    tree('evidence/rig_v07/dense_hand_finite_context', 'complete-v07-hand-contact-context')
    for name in ['dense-observation-digest.json','Dense-Scan-Observations.md']:
        one('evidence/rig_v07/'+name, 'complete-v07-all-clips-numerics')
    # Preserve all actual chronological sheets/videos and exact named extrema,
    # omitting only numbered playback PNGs reproducible from the same inputs.
    selected_capture = lambda p: p.suffix != '.png' or not p.stem.isdigit()
    tree('evidence/rig_v07/serialized_hand_cycles', 'complete-v07-actual-hand-cycles', png=True, predicate=selected_capture)
    tree('evidence/rig_v07/exported_functional_contract', 'current-export-functional-contract')
    tree('evidence/rig_v07/finger_probe_combined_peak', 'current-export-combined-curl-witness', png=True)
    for folder in ['raw','grounded','surface_scan']:
        tree('evidence/rig_v07/transitions/'+folder, 'completed-v07-offline-transition-observations')
    tree('evidence/rig_v07/transitions/finite_cycle_context', 'complete-transition-cycle-finite-context')
    tree('evidence/rig_v07/transitions/visual_review_v2', 'completed-v07-offline-transition-captures', png=True, predicate=selected_capture)
    one('evidence/rig_v07/transitions/contact-intent.json', 'completed-v07-offline-transition-observations')
    # Exact non-surface keys reconstruct every original full NPZ byte-for-byte;
    # this verified representation replaces1.43GB of duplicate P/N surfaces.
    tree('evidence/checkpoint03_transition_replay', 'lossless-transition-replay-inputs', arrays=True)
    tree('evidence/checkpoint03_attribute_replay', 'lossless-failed-attribute-trial-inputs', arrays=True)
    tree('evidence/transition_render_setup', 'transition-render-timing-and-rejected-attempts')
    for name in ['Independent-V07-Hand-Visual-Findings.md','hand-visual-findings-checkpoint.json',
                 'hand-cycle-review-progress.json','cap-uv-v02-native-appearance-review.json',
                 'cap-uv-v02-evidence-transfer.json','body-evidence-transfer-verification.json',
                 'body-clip-hand-shape-constancy.json',
                 'Independent-V07-Forearm-Wrist-Supplement.md','forearm-wrist-supplement-review.json',
                 'cap-normal-v02-native-appearance-review.json']:
        one('critic_evidence/rig_v07/'+name, 'completed-v07-bounded-independent-reviews')
    tree('critic_evidence/rig_v07/forearm_wrist_sequence', 'complete-forearm-wrist-supplement-captures',
         png=True, predicate=selected_capture)
    for folder in ['cap_uv_component_v01_independent','cap_uv_component_v02_independent',
                   'cap_normal_component_v01_independent']:
        tree('critic_evidence/rig_v07/'+folder, 'independent-causal-attribute-and-material-controls', arrays=True, png=True)
    for folder in ['cap_uv_repair/v01','cap_uv_repair/v02','cap_normal_repair/v01','cap_normal_repair/v02']:
        tree('evidence/rig_v07/'+folder, 'failed-appearance-control-reports-and-actual-views', arrays=True, png=True)
    tree('evidence/rig_v07/cap_normal_repair/v02/independent_mechanical', 'failed-normal-proposal-static-mechanics')
    one('critic_evidence/rig_v07/current_hand_contact_context/Independent-Witness-Disposition.json',
        'current-export-earlier-hand-witness-disposition')
    git = json.loads((ROOT / git_receipt).read_text())
    one(git_receipt, 'durable-git-reference')
    one(git['metadata'], 'durable-git-code-hash-inventory')

    rows = []
    validated_json = 0
    for rel, group in sorted(selected.items()):
        path = ROOT / rel
        data, stat = stable_bytes(path)
        privacy_check(path, data)
        digest = sha(data)
        if rel in EXACT and digest != EXACT[rel]:
            raise RuntimeError('Frozen input hash mismatch: ' + rel)
        if path.suffix == '.json' or path.name.endswith('.json.gz'):
            validated_json += 1
        rows.append({'path': rel, 'group': group, 'bytes': len(data), 'sha256': digest,
                     'source_mtime_ns': stat.st_mtime_ns})
    groups = defaultdict(lambda: {'files': 0, 'bytes': 0})
    for row in rows:
        groups[row['group']]['files'] += 1
        groups[row['group']]['bytes'] += row['bytes']
    pending = [
        'V07 cap appearance remains failed. UV-v02, no-normal-map, half-normal-v01, uniform-gray controls and the stronger closest-outward normal-v02 trial retain visible planar strips. No attribute trial is a final approved candidate.',
        'A bounded posed-only cap curvature diagnostic is the next planned repair. It is outside this snapshot and is not presented as completed or approved.',
        'Finish practical current-export contact/strain disposition and hand/body interaction review using completed4,239-pose all-clip evidence; do not average away appearance or deformation failures.',
        'Finish the independent practical review of the four completed transition captures, final corrected native appearance and the final whole-character ledger.',
        'Any physical geometry change must receive its own exact-source scope proof, current-hash full motion/contact/export and practical review; the v07 scan cannot transfer automatically.',
    ]
    exclusions = [
        'Source B and compact character substitutes. Five authoritative GLBs are stored whole; four failed attribute GLBs are retained as exact reconstructible prefix deltas.',
        'Git-backed code, code bundles, compiled libraries, caches, root README/CURRENT files, old ZIPs and credentials/private URLs.',
        'Redundant per-pose P/N/geometry caches; exact optimized endpoint archives are retained where they also contain authoritative TRS.',
        'Thousands of PNG playback frames where actual chronological JPG sheets, playable MP4s and complete frame-hash manifests remain.',
        'Superseded clipped-wrist camera collection and integration_hand_mcp_v03_schema_draft.',
        'Eight original large transition P/N archives are replaced only by verified lossless compact inputs; all eight complete original NPZ hashes were actually reconstructed. Restore them before using historical render manifests.',
        'Four full duplicate UV/normal diagnostic GLBs are replaced by verified byte-exact deltas from the included v07 base; their reports, failed native appearance reviews and actual controls remain.',
        'The newly planned posed-only cap geometry experiment and unfinished final whole-character/transition disposition are outside the selected snapshot, not implicitly approved.',
    ]
    plan = {'status': 'INVENTORY_ONLY_NOT_SNAPSHOTTED_NOT_ZIPPED_NOT_APPROVED',
            'archive_name': 'Slender-Character1-Repair-Checkpoint-03-Unapproved.zip',
            'generated_utc': datetime.now(timezone.utc).isoformat(),
            'git_checkpoint_currently_available': git, 'final_git_reference_pending': False,
            'source_file_count': len(rows), 'uncompressed_source_bytes': sum(r['bytes'] for r in rows),
            'valid_json_or_gzip_json_files': validated_json, 'groups': dict(sorted(groups.items())),
            'files': rows, 'unfinished_character_gates': pending,
            'pending_before_archive_freeze': ['Stable snapshot and exact declared-input checks',
                'ZIP CRC and all-entry SHA-256 verification', 'Separate archive-only review and authorized upload'],
            'exclusions': exclusions,
            'code_dependency_hashes_not_in_data_archive': code_dependencies,
            'unchanged_prior_archive': {'path': 'deliverables/Slender-Character1-Repair-Checkpoint-02-Unapproved.zip',
                'sha256': 'bde08c372aed08308123f85c6e555d03d10e12153ab2615b4f4cf2b0603f53d1'},
            'quality_approval': 'NOT_PROVIDED'}
    write(DEST / 'repair-checkpoint-03-inventory-plan.json', plan)
    requirements = json.loads((DEST / 'repair-checkpoint-02-staging/REQUIREMENTS-AND-GATES.json').read_text())
    requirements['milestones'][1]['status'] = 'REPAIRED_SOURCE_PRESERVED_COMBINED_CANDIDATE_EXISTS_NOT_APPROVED'
    requirements['milestones'][2]['status'] = 'V06_BODY_ONLY_REVIEW_COMPLETE_V07_WHOLE_CANDIDATE_REVIEW_IN_PROGRESS'
    requirements['detailed_original_requirements'].append('critic_evidence/rig_v06/whole-rig-ledger.json')
    requirements['threshold'] = {'whole_character_strictly_above': 9.0, 'project_motion_minimum': 9.5, 'target': 10,
                               'all_mandatory_checks_must_pass': True, 'missing_evidence_blocks_approval': True}
    write(DRAFT / 'REQUIREMENTS-AND-GATES.json', requirements)
    status = {'status': 'UNAPPROVED_INVENTORY_DRAFT_NOT_AN_ARCHIVE',
              'original_source_sha256': EXACT['source/01a011c7-d13a-74a3-aff4-45e8890012d9.glb'],
              'latest_candidate_sha256': EXACT['local_rig/character1-slender-rig-v07.glb'],
              'completed_scope': ['Exact selected original and bounded hand-repair provenance',
                  'Selected body/hand inputs frozen with component-specific review evidence',
                  'V06 body-only independent score 9.5; whole character not approved',
                  'V07 repaired-source parity, serialized mechanics and body-only equivalence proof',
                  'V07 all7 exported clips evaluated at4,239 stored-key-plus120Hz poses; numerical observations are not clearance approval',
                  'All12 hand-cycle videos and four declared transition-case captures completed; practical final gates remain open',
                  'All8 full transition NPZ hashes independently reproduced exactly from5,595,546B compact inputs',
                  'All4 failed attribute-trial GLBs restored byte-exact through the CLI from5,395,885B prefix deltas',
                  '156 saved transition poses compared with all cycle records: no novel literal pairs or greater finite-footprint extent',
                  'Independent forearm/wrist supplement bounded9.5; stronger normal-v02 native appearance remains failed'],
              'pending': pending, 'final_rig_approved': False, 'archive_built': False, 'uploaded': False}
    write(DRAFT / 'CHECKPOINT-STATUS.json', status)
    asset_rows = '\n'.join(f'| `{rel}` | `{digest}` |' for rel,digest in EXACT.items() if rel.endswith('.glb'))
    overview = f'''# Slender Character1 — Repair Checkpoint03 draft

**UNAPPROVED. Inventory only: no new ZIP, data snapshot or upload exists yet.**

This checkpoint preserves the selected taller/slender Meshy source A, the bounded copy-only finger repair, frozen rig inputs, actual motion evidence and unresolved acceptance gates. It is a resumption package, not a completed character delivery. The original Meshy source and Checkpoint02 remain unchanged.

## Exact model roles

| Asset | SHA-256 |
| --- | --- |
{asset_rows}

The original A is the user-selected Arctic Aviator task `01a011c7-d13a-74a3-aff4-45e8890012d9`. The repaired v02 source intentionally changes only the declared hand slots/inner walls; original non-hand geometry and all textures/materials retain their preservation evidence. V05 is a rejected historical rig retained because current hand tools evaluate its original 78-joint world transforms, inverse binds and clips. V06 is the 90-joint body integration trial with a bounded body-only independent 9.5 review. V07 is the 120-joint combined candidate with the final MCP hand input, two elbow helpers and replacement functional HandRanges; its whole-character gates remain open.

The inherited V06 purpose strings inside v07's immutable input manifest are corrected by `evidence/rig_v07/Candidate-Scope-Erratum.json`. They do not approve any clip, and none of those frozen bytes was changed.

## What is currently established

The v06 all-body scan completed 1,543/1,543 poses and preserved actual contacts for classification. The independent critic reviewed full cycles, both 115-degree knee probes, waist/axilla contexts and actual foot-roll evidence. Its 9.5 score applies only to the stated body scope; the whole-rig ledger keeps hand/transition/export gates open.

V07 preserves the repaired source's exact position/normal/UV/index bytes, images and material semantics. Its serialized weights, 120-joint hierarchy, inverse binds and seven clips match the frozen payload. A separate proof establishes exact v06→v07 body deformation for 172,271 body-only triangles across five body clips. The 13,179 triangles touching changed hand rows and their interactions are excluded from that transfer. The new full v07 scan still evaluates every triangle and all seven clips.

The complete v07 scan now contains4,239/4,239 poses across all seven clips, every stored key and gaps no greater than1/120s. It retains all28 source-rest contacts and all later events without inferring they are harmless. All positions/normals are finite, exact-coincident rows remain together, and no sampled exported-clip vertex is below the original floor. The hand finite-footprint addendum resolves119 arithmetic gaps at70-digit precision without changing collision events or tolerances. These observations do not approve appearance, contact or anatomy.

The completed MCP hand handoff and PIP/CMC/Index-DIP proposals are stored with their exact named-helper contracts and fractional latent Ring proof. The12 current-export hand videos and four declared transition captures are complete; their final practical dispositions remain separate. The selected40/24 Right Ring profile must not be applied again after helper redistribution.

## Reproduction and code

Data paths preserve the workroot layout. Restore Git repository `ksolo21-web/HAVENLINE`, branch `art/character1-slender-rig-trial-2026-11-30`, code prefix `tools/character1-slender-rig-trial-2026-11-30`. The selected durable code commit is `{git['commit']}` (tree `{git['tree']}`). Its receipt and code hash inventory accompany this data. Git-backed code is intentionally excluded from the data ZIP.

The exact original/repaired GLBs, payloads, landmarks, original heat basis, selected weights/keys and helper definitions are the replay authority. All source geometry axes remain +X character-left, +Y up, +Z front. Rig definition rest translations are world-space. Unreferenced original rows are retained; negative original-to-unique entries must not be used as valid welded indices.

Frozen scan plans/receipts retain their historical absolute paths and code hashes. At a new workroot, prepare a new read-only scan plan against the restored exact inputs; do not rewrite old receipts and call them the old run. Raw triangle contacts, source-relative attribution and practical critic classifications remain separate. Intersection-segment length is not penetration depth.

## Evidence selection

This draft inventories {len(rows):,} stable files totaling {sum(r['bytes'] for r in rows):,} uncompressed bytes. It retains every completed v06/v07 per-pose numeric/contact receipt, actual chronological review sheets, playable full-cycle MP4s, frame-hash manifests and selected full-resolution focus views. It omits duplicate numbered playback PNGs and reconstructible per-pose surface caches. A few optimized endpoint NPZs also contain surface arrays, but their authoritative local/world TRS shares the same frozen file and is preserved byte-for-byte.

The eight original transition NPZs total1,431,187,580bytes. `evidence/checkpoint03_transition_replay` stores all exact non-surface arrays in5,595,546bytes plus a manifest. The builder and a separate reviewer independently reconstructed all120 array specifications and all eight full NPZ SHA-256 values; the separate audit also checked every restored ZIP CRC. Restore with `pipeline_tools/compact_transition_checkpoint.py restore --destination evidence/checkpoint03_transition_replay --workroot <restored-data-root> --output-root <fresh-output-root>`. The exact v07 GLB and pinned mixer are required. Raw P/N comes from the stored raw global matrices; grounded P must be raw P plus the stored lift in the original addition order. Skinning corrected globals would change rounding and is not the recorded operation. The restorer refuses to overwrite files and verifies complete original NPZ hashes before historical manifests are reused.

The four failed UV/normal diagnostic GLBs total275,055,072bytes. Their exact padded JSON chunks and appended BIN data are stored in5,395,885bytes under `evidence/checkpoint03_attribute_replay`; the entire v07 BIN prefix is reused byte-for-byte. The restore CLI was actually run for all four models and their complete original file hashes matched. Restore with `pipeline_tools/compact_glb_prefix_trials.py restore --destination evidence/checkpoint03_attribute_replay --workroot <restored-data-root> --output-root <fresh-output-root>`. Failed appearance evidence remains failed after reconstruction.

All156 saved transition poses were compared with the4,239 completed exported-cycle samples. The46 transition pairs all occur in the cycle records; none exceeds its recorded cycle maximum finite-footprint straddle or coplanar area. The18 pairs absent at source rest remain explicitly listed and attributed. These numerical observations support the critic's work but do not supply the still-open practical mixer disposition.

The closest-outward normal-v02 trial is now a documented native appearance failure. The independent forearm/wrist supplement is a bounded9.5 visual result, not whole-character approval. The next posed-only cap geometry diagnostic is planned/outside this snapshot. This package never includes source B, compact substitutes, private/signed URLs, credentials, compiled caches, old ZIPs or a second copy of Git code.

## Gates still open

{chr(10).join('- ' + item for item in pending)}

Acceptance remains strictly above 9.0, with the existing motion minimum 9.5 and every mandatory check passed; target 10. Missing/untested evidence blocks final approval. Preserve all seven clips, actual both-hand independent digit and functional contact checks, deep knee range, source-relative clothing/boot/cuff behavior, explicit Walk↔Run transitions and current-hash export/native review. Believable foot planting is required; exact stationarity of every near-contact material point is not an extra gate.

This is a local source-specific rig of a Meshy asset validated through img2threejs and independent review. It does not claim a completed hosted Meshy auto-rig, Mixamo bind-axis compatibility, arbitrary runtime blends, prop interaction or active-game integration.
'''
    (DRAFT / 'RESUME-README.md').write_text(overview)
    print(json.dumps({k:v for k,v in plan.items() if k not in {'files', 'exclusions', 'code_dependency_hashes_not_in_data_archive'}}, indent=2))


if __name__ == '__main__':
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--git-receipt', default='evidence/setup/repair05-code-checkpoint.json')
    inventory(parser.parse_args().git_receipt)
