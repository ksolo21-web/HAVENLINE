"""Keep the opt-in ceremony fixture off every World 1 release path."""
import configparser
import fnmatch
from pathlib import Path
from zipfile import ZipFile

TAG = "havenline_test_grant"
STAND_IN = "tests/field_test_grant_adapter.gd"
TABLE = "tests/data/w1_level_complete_grants.json"
TEST_FILES = frozenset({STAND_IN, TABLE})


def release_preset(debug_preset):
    return debug_preset.replace(f'custom_features="{TAG}"', 'custom_features="havenline_window_metrics"', 1).replace(
        'exclude_filter="', 'exclude_filter="tests/*,', 1
    )


def _patterns(section, key):
    return [piece.strip() for piece in section.get(key, "").strip('"').split(",") if piece.strip()]


def check_presets(paths, *, allow_ci_debug=False):
    for path in paths:
        config = configparser.ConfigParser(interpolation=None)
        config.read(path)
        presets = [part for part in config if part.startswith("preset.") and part.count(".") == 1]
        if not presets:
            raise ValueError(f"No export presets in {path.name}")
        for part in presets:
            section = config[part]
            features = _patterns(section, "custom_features")
            if allow_ci_debug and section.get("name") == '"Android CI Debug"':
                if TAG not in features:
                    raise ValueError("Level 1 debug fixture is missing its opt-in feature.")
                if any(fnmatch.fnmatchcase(file, pattern) for file in TEST_FILES
                       for pattern in _patterns(section, "exclude_filter")):
                    raise ValueError("Level 1 debug preset excludes its opted-in fixture.")
                continue
            if TAG in features:
                raise ValueError(f"Test grant feature found in {path.name} {part}.")
            # The two fixture paths must be excluded even when all_resources
            # or a broad include would otherwise include them.
            for file in TEST_FILES:
                if not any(fnmatch.fnmatchcase(file, pattern) for pattern in _patterns(section, "exclude_filter")):
                    raise ValueError(f"Release could export {file} through {path.name} {part}.")


def check_release_artifact(path):
    with ZipFile(path) as archive:
        for item in archive.namelist():
            if any(Path(file).stem in item for file in TEST_FILES):
                raise ValueError("Test grant fixture found in release archive.")
            if item.endswith("project.binary") and TAG.encode() in archive.read(item):
                raise ValueError("Test grant feature found in release project settings.")
            if "global_script_class_cache" in item and b"field_test_grant_adapter" in archive.read(item):
                raise ValueError("Test grant adapter registered as a release class.")


if __name__ == "__main__":
    import argparse

    command = argparse.ArgumentParser(description=__doc__)
    command.add_argument("--debug-preset", type=Path)
    command.add_argument("--release-preset", type=Path, action="append", default=[])
    command.add_argument("--release-artifact", type=Path)
    options = command.parse_args()
    if options.debug_preset:
        check_presets([options.debug_preset], allow_ci_debug=True)
    if options.release_preset:
        check_presets(options.release_preset)
    if options.release_artifact:
        check_release_artifact(options.release_artifact)
    print("Level completion export boundary passed.")
