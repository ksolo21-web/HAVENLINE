"""Verify an Android release candidate can update the originally distributed playground."""
import argparse
import re
import subprocess
from pathlib import Path

ORIGINAL_CERT = "8be1ef464092d5d6881886bd1eb52fd65edb0f4c4436215f96011cd0b9ad286a"
ORIGINAL_PACKAGE = "com.kaleb.havenline.checkpoint10"

def inspect(apk, tools):
    result = subprocess.check_output([tools / "aapt2", "dump", "badging", apk], text=True)
    package = re.search(r"^package: name='([^']+)' versionCode='([0-9]+)'", result, re.MULTILINE)
    signed = subprocess.check_output([tools / "apksigner", "verify", "--verbose", "--print-certs", apk], text=True)
    signers = re.findall(r"^Signer #[0-9]+ certificate SHA-256 digest: ([0-9a-f]+)$", signed, re.MULTILINE)
    return package.group(1), int(package.group(2)), signers

if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("apk", type=Path)
    parser.add_argument("build_tools", type=Path)
    args = parser.parse_args()
    package, version, signers = inspect(args.apk, args.build_tools)
    failures = []
    if package != ORIGINAL_PACKAGE:
        failures.append("Android package differs from 0.10.1")
    if version <= 11:
        failures.append("versionCode must exceed 11")
    if signers != [ORIGINAL_CERT]:
        failures.append("signature differs from the original checkpoint signing identity")
    if failures:
        raise SystemExit("Release blocked: " + ", ".join(failures))
    subprocess.run([args.build_tools / "zipalign", "-c", "-P", "16", "4", args.apk], check=True)
    print("Original signing certificate, package, version increase and alignment verified.")
