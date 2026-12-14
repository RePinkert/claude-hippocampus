#!/usr/bin/env python3
import argparse
import datetime as dt
import os
import re
import shutil
import sys

SESSION_NAME_RE = re.compile(r"^(\d{4}-\d{2}-\d{2}-\d{4})\.md$")
CONSOLIDATED_RE = re.compile(r"^\[consolidated\s+(\d{4}-\d{2}-\d{2}-\d{4})\]")
LAST_UPDATED_RE = re.compile(r"<!--\s*最后更新:\s*\d{4}-\d{2}-\d{2}\s*-->")

MEMORY_TEMPLATE = """# Workspace Memory

## Projects
| # | 项目 | 状态 | 记忆文件 |
|---|------|------|---------|
| | | | |

## Current Focus
- [待填写]

## Session Protocol
- **开始**：读取 `<auto-memory-dir>/MEMORY.md` + `<auto-memory-dir>/projects/<项目>.md`
- **结束**：运行 `python scripts/hippocampus.py now` 获取时间戳，写入 `<auto-memory-dir>/sessions/<timestamp>.md`
- **巩固**：执行 `/consolidate`
"""


def read_utf8(path: str) -> str:
    with open(path, "rb") as f:
        raw = f.read()
    if raw.startswith(b"\xef\xbb\xbf"):
        raise ValueError(f"UTF-8 BOM detected: {path}")
    return raw.decode("utf-8")


def write_utf8_no_bom(path: str, content: str) -> None:
    os.makedirs(os.path.dirname(os.path.abspath(path)), exist_ok=True)
    with open(path, "wb") as f:
        f.write(content.encode("utf-8"))


def cmd_init(memory_dir: str) -> int:
    os.makedirs(os.path.join(memory_dir, "projects"), exist_ok=True)
    os.makedirs(os.path.join(memory_dir, "sessions"), exist_ok=True)
    mem_path = os.path.join(memory_dir, "MEMORY.md")
    if os.path.exists(mem_path):
        print(f"ALREADY_INITIALIZED: {mem_path}")
        return 0
    write_utf8_no_bom(mem_path, MEMORY_TEMPLATE)
    print(f"INITIALIZED: {memory_dir}")
    return 0


def cmd_scan(memory_dir: str, line_limit: int = 150) -> int:
    sessions_dir = os.path.join(memory_dir, "sessions")
    projects_dir = os.path.join(memory_dir, "projects")
    pending = []
    if os.path.isdir(sessions_dir):
        for name in sorted(os.listdir(sessions_dir)):
            full = os.path.join(sessions_dir, name)
            if not os.path.isfile(full) or not name.endswith(".md"):
                continue
            text = read_utf8(full)
            first = text.splitlines()[0] if text.splitlines() else ""
            if not CONSOLIDATED_RE.match(first):
                pending.append(name)
    oversized = []
    if os.path.isdir(projects_dir):
        for name in sorted(os.listdir(projects_dir)):
            full = os.path.join(projects_dir, name)
            if os.path.isfile(full) and name.endswith(".md"):
                lines = len(read_utf8(full).splitlines())
                if lines > line_limit:
                    oversized.append((name, lines))
    print(f"UNCONSOLIDATED ({len(pending)}): {', '.join(pending) if pending else 'none'}")
    print(
        f"OVERSIZED_PROJECTS (>{line_limit} lines): "
        + (", ".join(f"{n}({c})" for n, c in oversized) if oversized else "none")
    )
    return 0


def cmd_mark_and_archive(memory_dir: str, session_files: list[str], touch_projects: list[str]) -> int:
    sessions_dir = os.path.join(memory_dir, "sessions")
    archive_dir = os.path.join(sessions_dir, "archive")
    os.makedirs(archive_dir, exist_ok=True)
    archived = []

    for item in session_files:
        name = os.path.basename(item)
        src = item if os.path.isabs(item) else os.path.join(sessions_dir, name)
        m = SESSION_NAME_RE.match(name)
        if not m:
            print(f"ERROR: session filename must match YYYY-MM-DD-HHMM.md: {name}", file=sys.stderr)
            return 1
        ts = m.group(1)
        text = read_utf8(src)
        first = text.splitlines()[0] if text.splitlines() else ""
        if not CONSOLIDATED_RE.match(first):
            text = f"[consolidated {ts}]\n{text}"
            write_utf8_no_bom(src, text)
        dst = os.path.join(archive_dir, name)
        shutil.move(src, dst)
        archived.append(name)

    today = dt.date.today().isoformat()
    for proj in touch_projects:
        p = proj if os.path.isabs(proj) else os.path.join(memory_dir, "projects", os.path.basename(proj))
        if os.path.isfile(p):
            text = read_utf8(p)
            marker = f"<!-- 最后更新: {today} -->"
            if LAST_UPDATED_RE.search(text):
                text = LAST_UPDATED_RE.sub(marker, text)
            write_utf8_no_bom(p, text)

    print(f"ARCHIVED ({len(archived)}): {', '.join(archived)}")
    return 0


def cmd_verify(memory_dir: str) -> int:
    errors = []
    for root, _, files in os.walk(memory_dir):
        for name in sorted(files):
            if not name.endswith(".md"):
                continue
            full = os.path.join(root, name)
            try:
                text = read_utf8(full)
            except Exception as e:
                errors.append(str(e))
                continue
            if os.path.basename(root) == "archive":
                m = SESSION_NAME_RE.match(name)
                if m:
                    expected = f"[consolidated {m.group(1)}]"
                    first = text.splitlines()[0] if text.splitlines() else ""
                    if first.strip() != expected:
                        errors.append(f"{full}: expected first line '{expected}', got '{first.strip()}'")
    if errors:
        for e in errors:
            print(f"ERROR: {e}", file=sys.stderr)
        return 1
    print(f"OK: {memory_dir} verified (UTF-8 no-BOM & archive timestamps valid).")
    return 0


def main() -> int:
    parser = argparse.ArgumentParser(description="UTF-8 safe hippocampus memory CLI.")
    sub = parser.add_subparsers(dest="cmd", required=True)

    sub.add_parser("now", help="Print current YYYY-MM-DD-HHMM timestamp")

    p_init = sub.add_parser("init", help="Initialize workspace memory directory")
    p_init.add_argument("memory_dir")

    p_scan = sub.add_parser("scan", help="List unconsolidated sessions and oversized project docs")
    p_scan.add_argument("memory_dir")
    p_scan.add_argument("--limit", type=int, default=150)

    p_arch = sub.add_parser("archive", help="Prepend exact filename timestamp and archive session logs")
    p_arch.add_argument("memory_dir")
    p_arch.add_argument("sessions", nargs="+")
    p_arch.add_argument("--touch-project", action="append", default=[])

    p_ver = sub.add_parser("verify", help="Verify UTF-8 no-BOM encoding and archive timestamp integrity")
    p_ver.add_argument("memory_dir")

    args = parser.parse_args()
    if args.cmd == "now":
        print(dt.datetime.now().strftime("%Y-%m-%d-%H%M"))
        return 0
    if args.cmd == "init":
        return cmd_init(args.memory_dir)
    if args.cmd == "scan":
        return cmd_scan(args.memory_dir, args.limit)
    if args.cmd == "archive":
        return cmd_mark_and_archive(args.memory_dir, args.sessions, args.touch_project)
    if args.cmd == "verify":
        return cmd_verify(args.memory_dir)
    return 1


if __name__ == "__main__":
    raise SystemExit(main())
