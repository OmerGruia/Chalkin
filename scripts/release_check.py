#!/usr/bin/env python3
"""The gate every App Store release has to pass. docs/RELEASE_CHECKLIST.md explains the steps.

    python3 scripts/release_check.py                 # every automatic check, under a minute
    python3 scripts/release_check.py --urgent        # same checks, shorter list for people
    python3 scripts/release_check.py device "iPad"   # install the checked build, see it stay open
    python3 scripts/release_check.py ready           # may this be submitted? every box ticked?
    python3 scripts/release_check.py save-fixture    # after a release: keep its save files

A passed run writes build-ios/release_ok.json, tied to the exact Chalkin.pck and version, and
docs/releases/<version>-<build>.md with the steps for people. Xcode asks `archive-gate` when it
archives (scripts/patch_ios_downloads.py adds that), and refuses without a passed run.
"""

from __future__ import annotations

import contextlib
import datetime
import hashlib
import io
import json
import os
import plistlib
import re
import shutil
import subprocess
import sys
import tempfile
import time
import urllib.request
from concurrent.futures import ThreadPoolExecutor
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
import set_version  # noqa: E402

ROOT = Path(__file__).resolve().parent.parent
CLIENT = ROOT / "client-godot"
XCODE = Path(os.environ.get("CHALKIN_BUILD_IOS", ROOT / "build-ios"))
PCK, STAMP = XCODE / "Chalkin.pck", XCODE / "release_ok.json"
CHECKLIST, RECORDS = ROOT / "docs/RELEASE_CHECKLIST.md", ROOT / "docs/releases"
FIXTURES = CLIENT / "tests/fixtures/saves"
E2E = CLIENT / "tests/e2e.gd"
SCREENS = {"iPhone": "393x852", "iPad": "1180x820"}
GODOT = os.environ.get("GODOT", "godot")
BUNDLE_ID = "com.omergruia.chalkin"
USER_DIR = "Library/Application Support/Godot/app_userdata/Chalkin"
ICLOUD = "com.apple.developer.ubiquity-kvstore-identifier"
APP_GROUP = "group.com.omergruia.chalkin"
APP_GROUP_KEY = "com.apple.security.application-groups"
WIDGET_ENTITLEMENTS = CLIENT / "ios/widget/ChalkinWidget.entitlements"


class Failed(Exception):
    pass


def sha(path: Path) -> str:
    return hashlib.sha256(path.read_bytes()).hexdigest()


def git(*args: str) -> str:
    return subprocess.run(["git", "-C", str(ROOT), *args], capture_output=True, text=True, check=True).stdout.strip()


def run(cmd: list, log: Path, timeout: int = 900, **kw) -> tuple[int, str]:
    try:
        done = subprocess.run([str(c) for c in cmd], stdout=subprocess.PIPE, stderr=subprocess.STDOUT, text=True, errors="replace", timeout=timeout, **kw)
        code, text = done.returncode, done.stdout
    except subprocess.TimeoutExpired as e:
        code, text = 124, (e.stdout or b"").decode(errors="replace") + f"\nstopped after {timeout} s"
    log.write_text(text, encoding="utf-8")
    return code, text


def version() -> tuple[str, str]:
    with contextlib.redirect_stdout(io.StringIO()):
        found = set_version.read(ROOT, XCODE)
    if any(len(v) != 1 for v in found.values()):
        raise Failed("the version is not the same everywhere: use scripts/set_version.py")
    return found["version"].pop(), found["build"].pop()


# ---------------------------------------------------------------- automatic checks


def check_git(_tmp: Path) -> str:
    dirty = git("status", "--porcelain", "--", ".", ":!docs", ":!downloads-host/released.txt")
    if dirty:
        raise Failed("not everything is committed:\n" + dirty)
    return git("rev-parse", "--short", "HEAD")


def check_version(_tmp: Path) -> str:
    v, build = version()
    if git("tag", "--list", f"v{v}"):
        raise Failed(f"{v} is already released: raise it with scripts/set_version.py")
    return f"{v} ({build})"


def check_icloud(_tmp: Path) -> str:
    if ICLOUD not in (XCODE / "Chalkin/Chalkin.entitlements").read_text(encoding="utf-8"):
        raise Failed("iCloud is not in Chalkin.entitlements: AFTER_ENROLLMENT.md, part B")
    return "gifts are kept in iCloud"


def _has_app_group(entitlements_path: Path) -> bool:
    if not entitlements_path.is_file():
        return False
    data = plistlib.loads(entitlements_path.read_bytes())
    groups = data.get(APP_GROUP_KEY, [])
    return isinstance(groups, list) and APP_GROUP in groups


def _widget_versions(pbxproj: Path) -> list[tuple[str, str]]:
    text = pbxproj.read_text(encoding="utf-8")
    target_m = re.search(
        r"\w{24} /\* ChalkinWidget \*/ = \{\s*isa = PBXNativeTarget;.*?buildConfigurationList = (\w{24})",
        text,
        flags=re.S,
    )
    if not target_m:
        return []
    list_m = re.search(
        rf"{target_m.group(1)} /\*[^*]*\*/ = \{{.*?buildConfigurations = \((.*?)\);",
        text,
        flags=re.S,
    )
    if not list_m:
        return []
    out = []
    for cid in re.findall(r"\w{24}", list_m.group(1)):
        block_m = re.search(rf"{cid} /\*[^*]*\*/ = \{{.*?buildSettings = \{{(.*?)\}};", text, flags=re.S)
        if not block_m:
            continue
        block = block_m.group(1)
        mv = re.search(r"MARKETING_VERSION = ([^;]+);", block)
        bv = re.search(r"CURRENT_PROJECT_VERSION = ([^;]+);", block)
        out.append((mv.group(1).strip() if mv else "", bv.group(1).strip() if bv else ""))
    return out


def check_widget(_tmp: Path) -> str:
    pbxproj = XCODE / "Chalkin.xcodeproj/project.pbxproj"
    if not pbxproj.is_file():
        raise Failed("project.pbxproj is missing")
    versions = _widget_versions(pbxproj)
    if not versions:
        raise Failed("ChalkinWidget target is missing: run scripts/patch_ios_widget.py")
    app_v, app_b = version()
    for wv, wb in versions:
        if (wv, wb) != (app_v, app_b):
            raise Failed(f"ChalkinWidget version {wv} ({wb}) differs from app {app_v} ({app_b}): run scripts/set_version.py")
    if not _has_app_group(XCODE / "Chalkin/Chalkin.entitlements"):
        raise Failed(f"{APP_GROUP} is missing from Chalkin.entitlements: run scripts/patch_ios_widget.py")
    if not _has_app_group(WIDGET_ENTITLEMENTS):
        raise Failed(f"{APP_GROUP} is missing from ChalkinWidget.entitlements: run scripts/patch_ios_widget.py")
    info_plist = XCODE / "Chalkin/Chalkin-Info.plist"
    info = plistlib.loads(info_plist.read_bytes()) if info_plist.is_file() else {}
    schemes = [s for entry in info.get("CFBundleURLTypes", []) if isinstance(entry, dict) for s in entry.get("CFBundleURLSchemes", [])]
    if "chalkin" not in schemes:
        raise Failed("chalkin URL scheme is missing from Chalkin-Info.plist: run scripts/patch_ios_widget.py")
    return f"ChalkinWidget {app_v} ({app_b}) and App Group are set up"


def check_pytest(tmp: Path) -> str:
    code, text = run([ROOT / "pipeline-python/.venv/bin/python", "-m", "pytest", "-q", ROOT / "pipeline-python/tests"], tmp / "pytest.log")
    if code:
        raise Failed(text[-1500:])
    return text.strip().splitlines()[-1]


def check_suite(tmp: Path) -> str:
    home = tmp / "suite"
    home.mkdir()
    code, text = run([GODOT, "--headless", "--path", CLIENT, "--script", "res://tests/run_headless_tests.gd"], tmp / "suite.log", env={**os.environ, "HOME": str(home)})
    summary = re.search(r"HEADLESS TEST SUMMARY: (.*)", text)
    if code or not summary:
        raise Failed("\n".join(line for line in text.splitlines() if "[FAIL]" in line)[:3000] or text[-1500:])
    return summary[1]


def check_export(tmp: Path) -> str:
    code, text = run([ROOT / "scripts/export_ios_data.sh"], tmp / "export.log")
    if code or "SCRIPT ERROR" in text:
        raise Failed(text[-1500:])
    return f"Chalkin.pck, {PCK.stat().st_size / 1e6:.1f} MB"


def check_host(_tmp: Path) -> str:
    """Every painting of every pack, whole: a wrong byte is a painting nobody can open."""
    url = re.search(r'^const BASE_URL := "(.*)"$', (CLIENT / "autoload/painting_fetch.gd").read_text(), re.M)[1]
    hidden = {a["id"] for a in json.loads((CLIENT / "assets/albums_unreleased.json").read_text())}
    wanted = {}
    for f in (CLIENT / "assets/packs").glob("pack_*/downloads.json"):
        if f.parent.name not in hidden:
            wanted.update({s: f"{f.parent.name}/{cid}" for cid, (s, _) in json.loads(f.read_text()).items()})

    def fetch(entry: tuple[str, str]) -> str:
        want, name = entry
        try:
            req = urllib.request.Request(f"{url}/{want[:32]}.bin", headers={"User-Agent": "chalkin-check"})
            with urllib.request.urlopen(req, timeout=60) as r:
                return "" if hashlib.sha256(r.read()).hexdigest() == want else f"{name}: damaged"
        except Exception as e:
            return f"{name}: {e}"

    with ThreadPoolExecutor(8) as pool:
        bad = [b for b in pool.map(fetch, wanted.items()) if b]
    if bad or not wanted:
        raise Failed(f"{len(bad)} of {len(wanted)} paintings cannot be downloaded:\n" + "\n".join(bad[:10]))
    return f"{len(wanted)} paintings are online and whole"


def play(stage: str, screen: str, home: Path, log: Path) -> str:
    code, text = run([GODOT, "--headless", "--main-pack", PCK, "--script", E2E, "--", stage, screen], log, timeout=300, cwd=home, env={**os.environ, "HOME": str(home)})
    summary = re.search(rf"^E2E {stage} \S+: (\d+) checks, 0 failed$", text, re.M)
    # `play` ends by killing itself, the way iOS ends an app.
    if not summary or code != (-9 if stage == "play" else 0):
        raise Failed(f"{stage} on {screen}:\n" + ("\n".join(x for x in text.splitlines() if "FAIL" in x or "SCRIPT ERROR" in x) or text[-1500:]))
    return summary[1]


def check_e2e(tmp: Path) -> str:
    def one(item: tuple[str, str]) -> int:
        name, screen = item
        home = tmp / f"e2e-{name}"
        home.mkdir()
        return sum(int(play(stage, screen, home, tmp / f"e2e-{name}-{stage}.log")) for stage in ("play", "again"))

    with ThreadPoolExecutor(2) as pool:
        return f"{sum(pool.map(one, SCREENS.items()))} checks on an iPhone and an iPad screen"


def check_upgrade(tmp: Path) -> str:
    olds = sorted(p for p in FIXTURES.iterdir() if p.is_dir())
    missing = [t for t in git("tag", "--list", "v*").split() if not (FIXTURES / t[1:]).is_dir()]
    if missing or not olds:
        raise Failed(f"no save files of {', '.join(missing) or 'any version'}: run save-fixture from that version")
    for old in olds:
        home = tmp / f"upgrade-{old.name}"
        shutil.copytree(old, home / USER_DIR)
        play("upgrade", SCREENS["iPhone"], home, tmp / f"upgrade-{old.name}.log")
    return "save files of " + ", ".join(p.name for p in olds)


CHECKS = [
    ("Everything is committed", check_git),
    ("New version number", check_version),
    ("iCloud is on", check_icloud),
    ("Home Screen widget", check_widget),
    ("Script tests", check_pytest),
    ("Game tests", check_suite),
    ("Game file for the app", check_export),
    ("Play the game file", check_e2e),
    ("Update from older versions", check_upgrade),
    ("Paintings on the web", check_host),
]


def check_all(urgent: bool) -> int:
    STAMP.unlink(missing_ok=True)
    bad, notes = 0, []
    tmp = Path(tempfile.mkdtemp(prefix="chalkin-release-"))

    def lane(checks: list) -> list[tuple[str, str, str]]:
        done = []
        for name, fn in checks:
            t0 = time.time()
            try:
                note = fn(tmp)
                print(f"  ok    {name}: {note} ({time.time() - t0:.0f} s)", flush=True)
                done.append((name, note, ""))
            except Exception as e:
                print(f"  FAIL  {name}: {str(e) or repr(e)}", flush=True)
                done.append((name, "", str(e) or repr(e)))
        return done

    # Side by side: the web, the tests, and the game file with what plays it.
    apart = [[c for c in CHECKS if c[1] is check_host], [c for c in CHECKS if c[1] in (check_pytest, check_suite)]]
    lanes = [[c for c in CHECKS if not any(c in a for a in apart)], *apart]
    with ThreadPoolExecutor(3) as pool:
        for name, note, error in [x for done in pool.map(lane, lanes) for x in done]:
            bad += bool(error)
            notes.append(f"- {name}: {note}")
    if bad:
        print(f"\nNOT READY: {bad} of {len(CHECKS)} checks failed. Logs: {tmp}")
        return 1
    shutil.rmtree(tmp)
    v, build = version()
    STAMP.write_text(json.dumps({"version": v, "build": build, "pck": sha(PCK), "commit": git("rev-parse", "HEAD"), "client": git("rev-parse", "HEAD:client-godot")}, indent=2))
    record = RECORDS / f"{v}-{build}.md"
    RECORDS.mkdir(parents=True, exist_ok=True)
    if record.exists():
        # The game may have changed since people tested it.
        old = record.read_text(encoding="utf-8")
        if sha(PCK) not in old:
            record.write_text(new_record(v, build, urgent, notes), encoding="utf-8")
            print("The game file changed: the steps for people start again.")
    else:
        record.write_text(new_record(v, build, urgent, notes), encoding="utf-8")
    print(f"\nPASSED. Xcode may archive {v} ({build}). Next: the steps in {record.relative_to(ROOT)}")
    return 0


def new_record(v: str, build: str, urgent: bool, notes: list[str]) -> str:
    steps = re.search(r"<!-- steps -->\n(.*?)<!-- /steps -->", CHECKLIST.read_text(encoding="utf-8"), re.S)[1]
    if urgent:
        steps = "\n".join(line for line in steps.splitlines() if "(not for an urgent fix)" not in line) + "\n"
    return (
        f"# {v} ({build}){', urgent fix' if urgent else ''}\n\n"
        "Tick a box as `[x]`. A step that does not apply: `[-]` with the reason at the end of the line, after `Reason:`.\n\n"
        f"{steps}\n## Automatic checks\n\n{datetime.date.today()}, all passed. Chalkin.pck `{sha(PCK)}`\n\n" + "\n".join(notes) + "\n"
    )


# ---------------------------------------------------------------- the gates


def stamp_problem() -> str:
    if not STAMP.is_file():
        return "the release checks have not passed: run python3 scripts/release_check.py"
    ok = json.loads(STAMP.read_text())
    if not PCK.is_file() or sha(PCK) != ok["pck"]:
        return "Chalkin.pck changed after the release checks: run python3 scripts/release_check.py again"
    v, build = version()
    if (v, build) != (ok["version"], ok["build"]):
        return f"the checks passed for {ok['version']} ({ok['build']}), not {v} ({build}): run them again"
    if git("rev-parse", "HEAD:client-godot") != ok["client"]:
        return "the game changed after the release checks: run python3 scripts/release_check.py again"
    return ""


def archive_gate() -> int:
    """Xcode runs this in every build; only archiving has ACTION=install."""
    if os.environ.get("ACTION") not in ("install", "archive"):
        return 0
    problem = stamp_problem()
    if problem:
        print(f"error: Not ready for the App Store: {problem}")
        return 1
    return 0


def open_steps(text: str) -> list[str]:
    out = []
    for line in text.splitlines():
        box = re.match(r"\s*- \[(.)\] (.*)", line)
        if box and not (box[1] in "xX" or (box[1] == "-" and re.search(r"Reason:\s*\S", box[2]))):
            out.append(box[2])
    return out


def ready() -> int:
    problem = stamp_problem()
    v, build = version()
    record = RECORDS / f"{v}-{build}.md"
    if problem or not record.is_file():
        print(f"NOT READY: {problem or f'{record} is missing'}")
        return 1
    text = record.read_text(encoding="utf-8")
    left = open_steps(text)
    if sha(PCK) not in text or "- [" not in text:
        left.append("the record belongs to another game file: run the checks again")
    for step in left:
        print("  open  " + step)
    print(f"NOT READY: {len(left)} steps open in {record.relative_to(ROOT)}" if left else f"READY: {v} ({build}) may be submitted.")
    return 1 if left else 0


# ---------------------------------------------------------------- device and save files


def device(wanted: str) -> int:
    """Installs what was checked, without exporting again, and sees that it stays open."""
    problem = stamp_problem()
    if problem:
        raise SystemExit("Not started: " + problem)
    lines = subprocess.run(["xcrun", "devicectl", "list", "devices"], capture_output=True, text=True).stdout.replace("’", "'").splitlines()
    # Only real devices: simulators and devices that are away say so in their state.
    found = [x for x in lines if wanted.replace("’", "'").lower() in x.lower() and re.search(r"\b(available|connected)\b", x)]
    udid = re.search(r"[0-9A-F]{8}-[0-9A-F]{16}", found[0]) if len(found) == 1 else None
    if not udid:
        raise SystemExit(f'"{wanted}" must match exactly one available device')
    log = XCODE / "DerivedData/release_device.log"
    code, text = run([ROOT / "scripts/build_ios.sh", "Release", "-destination", f"id={udid[0]}", "-allowProvisioningUpdates"], log)
    if code:
        raise SystemExit("\n".join(x for x in text.splitlines() if "error:" in x) or text[-1500:])
    app = XCODE / "DerivedData/Build/Products/Release-iphoneos/Chalkin.app"
    if sha(app / "Chalkin.pck") != sha(PCK):
        raise SystemExit("The app holds another game file than the one that was checked")
    base = ["xcrun", "devicectl", "device"]
    subprocess.run([*base, "install", "app", "--device", udid[0], str(app)], check=True, stdout=subprocess.DEVNULL)
    if subprocess.run([*base, "process", "launch", "--terminate-existing", "--device", udid[0], BUNDLE_ID], stdout=subprocess.DEVNULL).returncode:
        raise SystemExit("Installed, but it did not open. Is the device unlocked?")

    def pid() -> str:
        out = subprocess.run([*base, "info", "processes", "--device", udid[0]], capture_output=True, text=True).stdout
        return next((x.split()[0] for x in out.splitlines() if "/Chalkin.app/" in x), "")

    first, until = pid(), time.time() + 20
    while first and time.time() < until:
        if pid() != first:
            first = ""
        time.sleep(2)
    print(f"  ok    Chalkin opened on {wanted} and is still open after 20 s" if first else f"  FAIL  Chalkin closed by itself on {wanted}")
    return 0 if first else 1


def save_fixture() -> int:
    """Plays the current game file and keeps what it saved, for the update test of later versions."""
    v, _build = version()
    tmp = Path(tempfile.mkdtemp(prefix="chalkin-fixture-"))
    for stage in ("play", "again"):
        play(stage, SCREENS["iPhone"], tmp, tmp / f"{stage}.log")
    user, out = tmp / USER_DIR, FIXTURES / v
    shutil.rmtree(out, ignore_errors=True)
    out.mkdir(parents=True)
    for name in ("saves", "grants", "settings.json"):
        if (user / name).is_dir():
            shutil.copytree(user / name, out / name, ignore=shutil.ignore_patterns("*.bak", "*.tmp"))
        elif (user / name).is_file():
            shutil.copy(user / name, out / name)
    settings = json.loads((out / "settings.json").read_text())
    paintings = {}
    for f in sorted((out / "saves").glob("*__paint_by_number.json")):
        state = json.loads(f.read_text())
        cid = state["canvas_id"]
        paintings[cid] = {
            "pack": "hero_studio" if cid.startswith("hero_") else "paid",
            "ids": sorted(int(r) for r, s in state["region_state"].items() if s.get("hex")),
            "completion": settings["completed_canvases"][cid],
        }
    want = {k: settings[k] for k in ("owned_packs", "coins", "palette_stamps", "extra_hints")} | {"paintings": paintings}
    (out / "e2e_expected.json").write_text(json.dumps(want, indent=2) + "\n")
    shutil.rmtree(tmp)
    print(f"Saved {out.relative_to(ROOT)}: {len(paintings)} paintings. Commit it.")
    return 0


def main(args: list[str]) -> int:
    if args in ([], ["--urgent"]):
        return check_all(bool(args))
    if len(args) == 2 and args[0] == "device":
        return device(args[1])
    commands = {"archive-gate": archive_gate, "ready": ready, "save-fixture": save_fixture}
    if len(args) != 1 or args[0] not in commands:
        raise SystemExit(__doc__)
    return commands[args[0]]()


if __name__ == "__main__":
    try:
        sys.exit(main(sys.argv[1:]))
    except Failed as e:
        sys.exit(f"FAIL: {e}")
