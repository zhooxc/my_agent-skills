#!/usr/bin/env python3
"""Thin wrapper around the OmniCOM JSON CLI (version 1.1.7).

What it adds:
  * resolves the relocatable install directory instead of hard-coding one
  * forces UTF-8 so non-ASCII payloads survive a legacy console code page
  * converts {"ok": false, ...} into stderr text plus exit 1
  * normalizes a steps file written with a BOM (a BOM makes OmniCOM answer
    ok:false with an unreadable-script error)
  * NDJSON aware: monitor / --repeat output is parsed line by line

Usage:
    python oc.py where
    python oc.py info
    python oc.py ports --demo
    python oc.py send --port COM7 --data "AT" --expect OK --wait 2
    python oc.py steps steps.json               # strip BOM, validate, print clean path
    python oc.py session steps.json --port COM7
    python oc.py --pretty info
    python oc.py --raw send --port DEMO --data AT
    python oc.py --home D:\\Tools\\OmniCOM info

Exit codes: 0 ok, 1 OmniCOM reported ok:false, 2 a bad invocation (missing install
directory, unreadable or invalid steps file). Automation should branch on these, not
on the message text, which is localized.

Note: a --port is required on every port verb (there is no "current port" memory), and
`--home` must be the install directory (the one holding OmniCOM.pyz).
"""
from __future__ import annotations

import json
import os
import subprocess
import sys
import tempfile

for _stream in (sys.stdout, sys.stderr):
    try:
        _stream.reconfigure(encoding="utf-8", errors="replace")
    except Exception:
        pass

HINTS = [
    os.environ.get("OMNICOM_HOME", ""),
    r"D:\Fatmear\OmniCOM",
    r"C:\Fatmear\OmniCOM",
    os.getcwd(),
]


class UsageError(Exception):
    """Bad invocation: wrong path, unreadable step file. Exit code 2."""


def find_home(explicit: str | None = None) -> str:
    if explicit:
        if os.path.isfile(os.path.join(explicit, "OmniCOM.pyz")):
            return os.path.abspath(explicit)
        raise UsageError(f"--home {explicit} has no OmniCOM.pyz (pass the install "
                         "directory, not runtime\\ or omnicom-data)")
    for cand in HINTS:
        if cand and os.path.isfile(os.path.join(cand, "OmniCOM.pyz")):
            return os.path.abspath(cand)
    here = os.path.dirname(os.path.abspath(__file__))
    for cand in (here, os.path.dirname(here), os.path.dirname(os.path.dirname(here))):
        if os.path.isfile(os.path.join(cand, "OmniCOM.pyz")):
            return cand
    raise UsageError(
        "OmniCOM.pyz not found. Point OMNICOM_HOME at the folder that contains "
        "OmniCOM.pyz (the OmniCOM install directory).")


def argv_for(home: str) -> list[str]:
    exe = os.path.join(home, "runtime", "python.exe")
    pyz = os.path.join(home, "OmniCOM.pyz")
    if os.path.isfile(exe):
        return [exe, pyz]
    return [sys.executable, pyz]


def run(home: str, args: list[str]) -> tuple[int, str, str]:
    env = dict(os.environ)
    env["PYTHONIOENCODING"] = "utf-8"
    env["PYTHONHOME"] = ""
    env["PYTHONPATH"] = ""
    proc = subprocess.run(argv_for(home) + ["cli"] + args, cwd=home, env=env,
                          stdout=subprocess.PIPE, stderr=subprocess.PIPE)
    return (proc.returncode,
            proc.stdout.decode("utf-8", "replace"),
            proc.stderr.decode("utf-8", "replace"))


def clean_steps(path: str) -> str:
    try:
        with open(path, "rb") as fh:
            raw = fh.read()
    except OSError as exc:
        raise UsageError(f"cannot read steps file {path}: {exc.strerror}")
    if raw.startswith(b"\xef\xbb\xbf"):
        raw = raw[3:]
    try:
        doc = json.loads(raw.decode("utf-8-sig"))
    except (UnicodeDecodeError, json.JSONDecodeError) as exc:
        raise UsageError(f"steps file {path} is not valid UTF-8 JSON: {exc}")
    if not isinstance(doc, dict) or not isinstance(doc.get("steps"), list):
        raise UsageError("steps file must be a JSON object with a 'steps' array")
    fd, out = tempfile.mkstemp(prefix="omnicom-steps-", suffix=".json")
    with os.fdopen(fd, "wb") as fh:
        fh.write(json.dumps(doc, ensure_ascii=False).encode("utf-8"))
    return out


def emit(rc: int, out: str, err: str, pretty: bool, raw: bool) -> int:
    if raw or not out.strip():
        if out:
            sys.stdout.write(out)
        if err:
            sys.stderr.write(err)
        return rc
    docs = []
    for line in out.splitlines():
        if not line.strip():
            continue
        try:
            docs.append(json.loads(line))
        except json.JSONDecodeError:
            sys.stdout.write(out)
            if err:
                sys.stderr.write(err)
            return rc
    for doc in docs:
        text = json.dumps(doc, ensure_ascii=False, indent=2 if pretty else None)
        sys.stdout.write(text + "\n")
    if err.strip():
        sys.stderr.write(err)
    bad = [d for d in docs if isinstance(d, dict) and d.get("ok") is False]
    for doc in bad:
        sys.stderr.write("[not ok] %s\n" % (doc.get("error") or "unknown error"))
    return 1 if bad else rc


def main(argv: list[str]) -> int:
    home = None
    pretty = False
    raw = False
    rest: list[str] = []
    i = 0
    while i < len(argv):
        arg = argv[i]
        if arg == "--home":
            if i + 1 >= len(argv):
                sys.stderr.write("--home needs a directory\n")
                return 2
            home = argv[i + 1]
            i += 2
            continue
        if arg == "--pretty":
            pretty = True
            i += 1
            continue
        if arg == "--raw":
            raw = True
            i += 1
            continue
        rest.append(arg)
        i += 1

    if not rest or rest[0] in ("-h", "--help", "help"):
        sys.stdout.write(__doc__)
        return 0

    try:
        home = find_home(home)

        if rest[0] == "where":
            print(home)
            return 0

        if rest[0] == "steps":
            if len(rest) < 2:
                sys.stderr.write("usage: oc.py steps <steps.json>\n")
                return 2
            print(clean_steps(rest[1]))
            return 0

        tmp = None
        if rest[0] == "session" and len(rest) > 1 and rest[1].lower().endswith(".json"):
            tmp = clean_steps(rest[1])
            rest = ["session", "--script", tmp] + rest[2:]
    except UsageError as exc:
        sys.stderr.write("oc.py: %s\n" % exc)
        return 2

    try:
        rc, out, err = run(home, rest)
    finally:
        if tmp:
            try:
                os.unlink(tmp)
            except OSError:
                pass
    return emit(rc, out, err, pretty, raw)


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
