"""Build the portable Windows rehearsal folder from an official Node archive."""

import argparse
import hashlib
import json
from pathlib import Path
from zipfile import ZipFile, ZIP_DEFLATED

ROOT = Path(__file__).resolve().parent
NODE = "node-v24.14.0-win-x64"
SHA256 = "313fa40c0d7b18575821de8cb17483031fe07d95de5994f6f435f3b345f85c66"
VERSION = json.loads((ROOT / "package.json").read_text("utf-8"))["version"]
PREFIX = f"Rhine-{VERSION}/"
RUNTIME = PREFIX + "runtime/"
CMD = """@echo off
setlocal
chcp 65001 >nul
title Rhine Arts Hall - 4180
pushd "%~dp0" || (pause & exit /b 1)
if not exist "runtime\\node.exe" goto missing
if not exist "runtime\\stage.cjs" goto missing
echo Starting Rhine Arts Hall... Please keep this window open.
"runtime\\node.exe" "runtime\\stage.cjs"
if errorlevel 1 pause
popd
exit /b
:missing
echo Please extract the entire ZIP before opening this file.
echo 请先完整解压，再双击启动联调。
popd
pause
exit /b 1
"""


def notices():
    modules = ROOT.parent / "backend/node_modules"
    sections = []
    for f in sorted(modules.rglob("*")):
        if f.is_file() and f.name.lower().startswith(("license", "licence", "copying")):
            sections.append(str(f.relative_to(modules).as_posix()) + "\n" + f.read_text("utf-8", errors="replace"))
    return "\n\n".join(sections).encode("utf-8")


def build(source, output):
    if hashlib.sha256(source.read_bytes()).hexdigest() != SHA256:
        raise ValueError("Expected the verified " + NODE + ".zip")
    if not (ROOT / "dist/stage.cjs").exists():
        raise FileNotFoundError("Run npm run build in desktop first")
    pkg = Path("node_modules/@electric-sql/pglite")
    if not (ROOT / pkg / "dist/index.cjs").exists():
        raise FileNotFoundError("Run npm ci in desktop first")
    with ZipFile(source) as node, ZipFile(output, "w", ZIP_DEFLATED, compresslevel=6) as z:
        z.writestr(PREFIX + "启动联调.cmd", CMD.replace("\n", "\r\n").encode("utf-8"))
        guide = (ROOT / "使用说明.txt").read_text("utf-8").replace("\n", "\r\n")
        z.writestr(PREFIX + "使用说明.txt", guide.encode("utf-8-sig"))
        z.writestr(RUNTIME + "node.exe", node.read(NODE + "/node.exe"))
        z.writestr(RUNTIME + "NODE-LICENSE.txt", node.read(NODE + "/LICENSE"))
        z.writestr(RUNTIME + "THIRD-PARTY-NOTICES.txt", notices())
        z.write(ROOT / "dist/stage.cjs", RUNTIME + "stage.cjs")
        for f in sorted((ROOT / pkg).rglob("*")):
            if f.is_file() and not f.name.endswith((".map", ".d.ts", ".d.cts")):
                z.write(f, RUNTIME + f.relative_to(ROOT).as_posix())
    with ZipFile(output) as z:
        if z.testzip() is not None:
            raise RuntimeError("Package validation failed")
    print(output, output.stat().st_size)


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("node_zip", type=Path)
    parser.add_argument("output", type=Path)
    args = parser.parse_args()
    build(args.node_zip, args.output)
