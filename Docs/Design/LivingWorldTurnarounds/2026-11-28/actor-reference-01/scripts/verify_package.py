"""Verify static-reference identities, evidence bindings and gallery navigation.

Run from a repository checkout containing the pinned source commits. This checks
file integrity and completeness; independent pixel reviews are preserved records.
It does not turn static artwork into native-model or animation evidence.
"""
from pathlib import Path
from urllib.parse import unquote, urlparse
import collections
import hashlib
import json
import re
import struct
import subprocess

PACKAGE = Path(__file__).resolve().parents[1]
REPOSITORY = Path(subprocess.check_output(
    ['git', 'rev-parse', '--show-toplevel'], cwd=PACKAGE, text=True).strip())
manifest = json.loads((PACKAGE / 'selected-manifest.json').read_text())
BASE = manifest['base_commit']
checks = []

def verify(condition, label):
    if not condition:
        raise AssertionError(label)
    checks.append(label)

def digest(data):
    return hashlib.sha256(data).hexdigest()

def git_blob(data):
    return hashlib.sha1(b'blob ' + str(len(data)).encode() + b'\0' + data).hexdigest()

def git_bytes(commit, path):
    return subprocess.check_output(['git', 'show', commit + ':' + path], cwd=REPOSITORY)

def json_file(path):
    return json.loads(path.read_text())

def review_score(report):
    return report.get('minimum_applicable_dimension_score',
                      report.get('minimum_dimension_score', report.get('score')))

def mandatory_pass(report):
    return report.get('all_mandatory_checks_pass', report.get('all_mandatory_checks_passed'))

def read_repository_path(path):
    local = REPOSITORY / path
    return local.read_bytes() if local.is_file() else git_bytes(BASE, path)

expected_headings = ['front', 'front-left', 'left', 'rear-left', 'rear', 'rear-right', 'right', 'front-right']
requirements = json_file(PACKAGE / 'REQUIREMENTS.json')
candidates = json_file(PACKAGE / 'candidate-roster.json')['candidates']
selected = manifest['selected']
verify(digest((PACKAGE / 'REQUIREMENTS.json').read_bytes()) == manifest['requirements_sha256'], 'Frozen requirements identity')
verify(digest((PACKAGE / 'candidate-roster.json').read_bytes()) == manifest['candidate_roster_sha256'], 'Frozen roster identity')
verify(len(selected) == 29 and len({e['design_id'] for e in selected}) == 29, '29 unique selections')
verify({e['design_id'] for e in selected} == {e['design_id'] for e in candidates}, 'Exact actor roster coverage')
verify(dict(collections.Counter(e['category'] for e in selected)) == requirements['categories'] == manifest['categories'], '14 hostile / 6 prey / 7 pet / 2 survivor counts')
verify(dict(collections.Counter(e['disposition'] for e in selected)) == manifest['dispositions'], 'Selection disposition counts')
verify(sum(e['intended_view_count'] for e in selected) == 232 == manifest['labeled_views'], '232 intended labeled views')
verify(manifest['native_mesh_approval'] is False and manifest['rig_or_animation_approval'] is False and manifest['runtime_approval'] is False and manifest['task_closeout_or_shipping_approval'] is False, 'Static scope boundary')
for entry in selected:
    design = entry['design_id']
    data = read_repository_path(entry['repository_path'])
    verify(digest(data) == entry['sha256'] and git_blob(data) == entry['git_blob_sha'], design + ': exact image bytes')
    verify(len(data) == entry['size_bytes'] and data[:8] == b'\x89PNG\r\n\x1a\n' and list(struct.unpack('>II', data[16:24])) == entry['dimensions'], design + ': PNG identity and dimensions')
    verify(entry['intended_view_count'] == 8 and entry['intended_headings'] == expected_headings, design + ': heading metadata')
    report_path = PACKAGE / entry['review_json']
    report = json_file(report_path)
    verify(digest(report_path.read_bytes()) == entry['review_sha256'], design + ': exact independent report')
    verify(report.get('design_id') == design and mandatory_pass(report) is True and entry['all_mandatory_checks_pass'] is True, design + ': all mandatory review checks')
    score = review_score(report)
    verify(score >= 9.9 and score == entry['minimum_applicable_dimension_score'], design + ': unrounded applicable score')
    actual_image_hash = report.get('image', report.get('source'))['sha256']
    verify(actual_image_hash == entry['sha256'], design + ': critic reviewed selected image')
    verify((PACKAGE / entry['review_markdown']).is_file(), design + ': readable critic report')
    verify(entry['runtime_approval'] is False, design + ': no runtime approval')
    if 'requirements_sha256' in report:
        verify(report['requirements_sha256'] == manifest['requirements_sha256'], design + ': requirement binding')
    if 'requirements_binding' in report:
        verify(report['requirements_binding']['sha256'] == manifest['requirements_sha256'], design + ': requirement binding')

source_map = json_file(PACKAGE / 'source-map.json')
verify(len(source_map['entries']) == 24, '24 preserved original source bindings')
for source in source_map['entries']:
    data = git_bytes(source['source_commit'], source['repository_path'])
    verify(digest(data) == source['sha256'] and git_blob(data) == source['git_blob_sha'], source['design_id'] + ': pinned original identity')
    verify(data == git_bytes(BASE, source['repository_path']), source['design_id'] + ': base-tree original unchanged')

shield = next(e for e in selected if e['design_id'] == 'shield-raider')
rejected = json_file(PACKAGE / shield['preserved_rejection_report'])
verify(rejected['verdict'].startswith('REJECT') and mandatory_pass(rejected) is False, 'Original shield rejection retained')
verify(rejected['image']['sha256'] == shield['original_source']['sha256'] != shield['sha256'], 'Rejected r1 not selected in place of repaired r2')
verify(shield['disposition'] == 'REPAIRED', 'Shield r2 explicitly selected')

evidence = json_file(PACKAGE / 'evidence-manifest.json')
verify(evidence['evidence_images'] == len(evidence['entries']), 'Evidence count metadata')
actual_evidence = {str(p.relative_to(PACKAGE)) for p in (PACKAGE / 'review').rglob('*.png')}
verify(actual_evidence == {e['path'] for e in evidence['entries']}, 'All actual inspection PNGs listed exactly once')
for entry in evidence['entries']:
    data = (PACKAGE / entry['path']).read_bytes()
    verify(digest(data) == entry['sha256'] and git_blob(data) == entry['git_blob_sha'] and len(data) == entry['size_bytes'], entry['path'] + ': exact evidence image')

policy = json_file(PACKAGE / 'policy-binding.json')
verify(digest(git_bytes(policy['commit'], policy['path'])) == policy['sha256'], 'Exact repository acceptance policy')
prompts = json_file(PACKAGE / 'prompts.json')['prompts']
verify({p['id'] for p in prompts} == {p.stem for p in (PACKAGE / 'generated').glob('*.png')}, 'Complete prompts for six generated outputs')

def anchors(text):
    result = set()
    for heading in re.findall(r'^#{1,6}\s+(.+)$', text, re.M):
        result.add(re.sub(r'[^\w\- ]', '', heading.lower()).replace(' ', '-'))
    return result

navigation_files = [PACKAGE / 'README.md', PACKAGE / 'review/README.md', *sorted((PACKAGE / 'gallery').glob('*.md'))]
image_links = []
for document in navigation_files:
    text = document.read_text()
    for match in re.finditer(r'(!?)\[[^\]]*\]\(([^)]+)\)', text):
        image_link, link = match.groups()
        parsed = urlparse(link)
        if parsed.scheme in ('http', 'https'):
            if parsed.netloc == 'github.com' and parsed.path.startswith('/ksolo21-web/HAVENLINE/blob/'):
                ref, path = parsed.path.split('/blob/', 1)[1].split('/', 1)
                verify(len(git_bytes(ref, unquote(path))) > 0, document.name + ': pinned GitHub target ' + path)
            continue
        path_part, _, fragment = link.partition('#')
        target = (document.parent / unquote(path_part)).resolve() if path_part else document
        if target.is_file():
            target_data = target.read_bytes()
        else:
            target_data = git_bytes(BASE, str(target.relative_to(REPOSITORY)))
        verify(bool(target_data), document.name + ': local target ' + link)
        if fragment:
            verify(fragment in anchors(target_data.decode()), document.name + ': anchor ' + fragment)
        if image_link:
            image_links.append(str(target.relative_to(REPOSITORY)))
verify(collections.Counter(image_links) == collections.Counter(e['repository_path'] for e in selected), 'Every selected sheet rendered once across the four galleries')

print(json.dumps({
    'status':'PASS_PACKAGE_INTEGRITY_AND_NAVIGATION', 'checks_passed':len(checks),
    'selected_sheets':29, 'labeled_views':232,
    'categories':manifest['categories'], 'dispositions':manifest['dispositions'],
    'minimum_visual_review_score':min(e['minimum_applicable_dimension_score'] for e in selected),
    'all_mandatory_visual_checks_pass':True, 'evidence_images':len(evidence['entries']),
    'selected_manifest_sha256':digest((PACKAGE / 'selected-manifest.json').read_bytes()),
    'runtime_approval':False, 'native_mesh_or_animation_approval':False,
}, indent=2))
