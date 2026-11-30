#!/usr/bin/env python3
"""Reproduce a non-deliverable mechanical skin/export fixture on the real mesh."""
import argparse
import hashlib
import json
from pathlib import Path
import sys

import numpy as np
from scipy.spatial.transform import Rotation

from offline_rig_export import export_rig
sys.path.insert(0, str(Path(__file__).resolve().parent / 'deps'))
from render_glb import GLB


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('source', type=Path)
    parser.add_argument('--out', type=Path, required=True)
    args = parser.parse_args()
    model = GLB(args.source)
    world = np.repeat(np.eye(4)[None], 2, axis=0)
    world[0, :3, :3] = Rotation.from_euler('z', 90, degrees=True).as_matrix()
    world[0, :3, 3] = [.1, .2, .3]
    local = np.eye(4)
    local[:3, 3] = [.4, 0, 0]
    world[1] = world[0] @ local
    joints = np.zeros((len(model.pos), 4), dtype=np.uint16)
    joints[:, 0] = (model.pos[:, 0] > 0).astype(np.uint16)
    weights = np.zeros((len(model.pos), 4))
    weights[:, 0] = 1
    path = args.out / 'mechanical-fixture-not-a-character-rig.glb'
    report = export_rig(args.source, path, joint_names=['FixtureRoot', 'FixtureChild'],
                        parents=[-1, 0], joint_world_matrices=world,
                        joint_indices=joints, weights=weights,
                        clips=[{'name': 'KnownLocalTranslation', 'times': np.array([0., 1.]),
                                'channels': [{'joint': 1, 'path': 'translation',
                                              'values': np.array([[.4, 0, 0], [.5, 0, 0]])}]}],
                        expected_source_sha256=hashlib.sha256(args.source.read_bytes()).hexdigest(),
                        provenance={'fixture': True, 'notADeliverable': True})
    candidate = GLB(path)
    rest = model.pose()[0]
    delta = np.zeros_like(rest)
    delta[joints[:, 0] == 1, 1] = .1
    report.update(fixtureNotQualityApproval=True,
                  rest_max_abs_error=float(np.max(np.abs(candidate.pose()[0] - rest))),
                  endpoint_max_abs_error=float(np.max(np.abs(candidate.pose(0, 1)[0] - (rest + delta)))),
                  halfway_max_abs_error=float(np.max(np.abs(candidate.pose(0, .5)[0] - (rest + delta * .5)))))
    report['mechanicalFixturePass'] = max(report[k] for k in [
        'rest_max_abs_error', 'endpoint_max_abs_error', 'halfway_max_abs_error']) < 1e-6
    (args.out / 'fixture-check.json').write_text(json.dumps(report, indent=2) + '\n')
    print(json.dumps(report, indent=2))
    raise SystemExit(0 if report['mechanicalFixturePass'] else 1)


if __name__ == '__main__':
    main()
