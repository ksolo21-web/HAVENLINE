#!/usr/bin/env python3
"""Opt-in Android OAuth scaffolding for a Gradle export of World 1.

Adds, only when a return-to-app URI is supplied:
- an exported activity-alias whose VIEW/BROWSABLE intent-filter matches the
  exact scheme, host and path (no wildcards; https URIs get autoVerify for a
  verified App Link),
- the HavenlineAuthLink and HavenlineSecureStore Java bridges,
- permissions/internet=true and the havenline_auth_bridge feature in the
  staged preset,
- res://account/account_public.cfg with public values only.

Without HAVENLINE_REDIRECT_URI nothing changes, so existing exports stay
offline. Values are validated and never printed. Server credentials (a
service_role or sb_secret_ key) are refused.
"""
import argparse
import base64
import json
import os
import re
from pathlib import Path

FEATURE = "havenline_auth_bridge"
ALIAS = ".HavenlineAuthCallback"
PUBLIC_CONFIG = "account/account_public.cfg"
BRIDGES = ("HavenlineAuthLink.java", "HavenlineSecureStore.java")
PUBLIC_KEYS = ("supabase_url", "anon_key", "redirect_uri", "google_link_enabled", "gateway_path")
PLACEHOLDER = re.compile(r"(REPLACE|CHANGE[_-]?ME|TODO|PLACEHOLDER|YOUR[_-])", re.I)
SCHEME = re.compile(r"^[a-z][a-z0-9+.-]*$")
HOST = re.compile(r"^[a-z0-9]([a-z0-9-]*[a-z0-9])?(\.[a-z0-9]([a-z0-9-]*[a-z0-9])?)*$")
PATH = re.compile(r"^/[A-Za-z0-9._~/-]*[A-Za-z0-9._~-]$")


def split_redirect(uri):
    """Return (scheme, host, path) for an exact custom-scheme or https URI."""
    if not uri or PLACEHOLDER.search(uri) or any(c in uri for c in "*?#") or "://" not in uri:
        raise ValueError("Return-to-app URI must be an exact scheme://host/path without placeholders.")
    scheme, rest = uri.split("://", 1)
    host, slash, path = rest.partition("/")
    path = slash + path
    if scheme in ("http", "javascript", "data", "file") or not SCHEME.match(scheme):
        raise ValueError("Return-to-app URI scheme is not allowed.")
    if not HOST.match(host) or not PATH.match(path):
        raise ValueError("Return-to-app URI needs an explicit host and path.")
    return scheme, host, path


def is_secret_key(key):
    if key.startswith("sb_secret_"):
        return True
    parts = key.split(".")
    if len(parts) != 3:
        return False
    try:
        payload = json.loads(base64.urlsafe_b64decode(parts[1] + "=" * (-len(parts[1]) % 4)))
    except (ValueError, json.JSONDecodeError):
        return False
    return not isinstance(payload, dict) or payload.get("role") != "anon"


def callback_alias(scheme, host, path):
    verify = ' android:autoVerify="true"' if scheme == "https" else ""
    return f'''        <activity-alias
            android:name="{ALIAS}"
            android:targetActivity=".GodotApp"
            android:exported="true">
            <intent-filter{verify}>
                <action android:name="android.intent.action.VIEW" />
                <category android:name="android.intent.category.DEFAULT" />
                <category android:name="android.intent.category.BROWSABLE" />
                <data android:scheme="{scheme}" android:host="{host}" android:path="{path}" />
            </intent-filter>
        </activity-alias>
'''


def patch_manifest(manifest, uri):
    scheme, host, path = split_redirect(uri)
    text = manifest.read_text()
    if ALIAS in text:
        raise ValueError("OAuth callback alias already present.")
    marker = "\n    </application>"
    if text.count(marker) != 1 or 'android:name=".GodotApp"' not in text:
        raise ValueError("Unexpected pinned Gradle manifest.")
    manifest.write_text(text.replace(marker, "\n" + callback_alias(scheme, host, path) + marker.lstrip("\n"), 1))


def patch_preset(text):
    if "permissions/internet=false" not in text and "permissions/internet=true" not in text:
        raise ValueError("Preset has no internet permission line.")
    text = text.replace("permissions/internet=false", "permissions/internet=true")
    def add_feature(match):
        features = [f for f in match.group(1).split(",") if f]
        if FEATURE not in features:
            features.append(FEATURE)
        return f'custom_features="{",".join(features)}"'
    text, count = re.subn(r'custom_features="([^"]*)"', add_feature, text)
    if not count:
        raise ValueError("Preset has no custom_features line.")
    # The injected public config is not a Godot resource; include it by name.
    def add_include(match):
        patterns = [p for p in match.group(1).split(",") if p]
        if PUBLIC_CONFIG not in patterns:
            patterns.append(PUBLIC_CONFIG)
        return f'include_filter="{",".join(patterns)}"'
    text, count = re.subn(r'include_filter="([^"]*)"', add_include, text)
    if not count:
        raise ValueError("Preset has no include_filter line.")
    return text


def public_config(env):
    values = {
        "supabase_url": env.get("HAVENLINE_SUPABASE_URL", "").strip().rstrip("/"),
        "anon_key": env.get("HAVENLINE_ANON_KEY", "").strip(),
        "redirect_uri": env.get("HAVENLINE_REDIRECT_URI", "").strip(),
        "google_link_enabled": env.get("HAVENLINE_GOOGLE_LINK_ENABLED", "").strip().lower() in ("1", "true", "yes"),
        "gateway_path": env.get("HAVENLINE_GATEWAY_PATH", "/functions/v1/w1-account-gateway").strip(),
    }
    if values["anon_key"] and is_secret_key(values["anon_key"]):
        raise ValueError("Refusing a server credential as the client key. Use the publishable/anon key.")
    if values["supabase_url"] and not re.match(r"^https://[a-z0-9.-]+$", values["supabase_url"]):
        raise ValueError("Supabase URL must be https://<host>.")
    if not values["gateway_path"].startswith("/"):
        raise ValueError("Gateway path must start with '/'.")
    split_redirect(values["redirect_uri"])
    return values


def write_public_config(project, values):
    lines = ["; Generated in the private staging copy. Public client values only.", "[account]"]
    for key in PUBLIC_KEYS:
        lines.append(f"{key}={json.dumps(values[key])}")
    target = project / PUBLIC_CONFIG
    target.parent.mkdir(parents=True, exist_ok=True)
    target.write_text("\n".join(lines) + "\n")
    return target


def configure(project, build, preset_path, env=None):
    """Apply OAuth scaffolding to a staged project. Returns a value-free summary."""
    env = os.environ if env is None else env
    if not env.get("HAVENLINE_REDIRECT_URI", "").strip():
        return {"oauth": False}
    values = public_config(env)
    patch_manifest(build / "src/main/AndroidManifest.xml", values["redirect_uri"])
    java = build / "src/main/java/com/godot/game"
    java.mkdir(parents=True, exist_ok=True)
    for name in BRIDGES:
        (java / name).write_text(Path(__file__).with_name(name).read_text())
    preset_path.write_text(patch_preset(preset_path.read_text()))
    write_public_config(project, values)
    return {"oauth": True, "configured": bool(values["supabase_url"] and values["anon_key"]),
            "link_enabled": values["google_link_enabled"], "app_link": values["redirect_uri"].startswith("https://")}


def main():
    parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    parser.add_argument("project", type=Path)
    parser.add_argument("build", type=Path, help="android/build directory of the staged Gradle template")
    args = parser.parse_args()
    summary = configure(args.project.resolve(), args.build.resolve(), args.project.resolve() / "export_presets.cfg")
    print(json.dumps(summary, sort_keys=True))


if __name__ == "__main__":
    main()
