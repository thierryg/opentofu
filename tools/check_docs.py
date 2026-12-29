#!/usr/bin/env python3
"""Check the course sources. Prints every problem, exits 1 if there is any.

Checks: local links and paths, unique diagram IDs, schedule totals, literal
HCL snippets (tofu fmt), and the generated tables in README.md.

  check_docs.py            check
  check_docs.py --write    regenerate the README tables, then check
"""
from __future__ import annotations

import concurrent.futures
import os
import re
import shutil
import subprocess
import sys
from pathlib import Path

sys.dont_write_bytecode = True
import md2pdf  # noqa: E402

README = md2pdf.REPO / "README.md"
SCHEDULE = {"lecture": 935, "lab": 1015}
KINDS = {
    "sequenceDiagram": "Sequence", "stateDiagram-v2": "State", "classDiagram": "Class",
    "flowchart": "Flowchart", "timeline": "Timeline",
}
FENCE = re.compile(r"^```(\w+)([^\n]*)\n(.*?)^```$", re.M | re.S)
IMAGE = re.compile(r"!\[([DI]\d\d(?:\.\d+)?) ([^\]]*)\]\(([^)]+)\)")
LINK = re.compile(r"(?<!!)\[[^\]]*\]\(([^)\s]+)\)")
LAB_PATH = re.compile(r"`((?:labs|modules|policies|tools|provider-hil|book)/[\w./*-]+)`")

problems: list[str] = []


def main() -> int:
    modules = md2pdf.select_modules(None)
    catalog: dict[str, tuple[str, str, str]] = {}
    snippets: list[tuple[str, str]] = []
    pages = [(m.path, m.path.read_text(encoding="utf-8")) for m in modules]
    for extra in (README, md2pdf.REPO / "labs" / "README.md"):
        pages.append((extra, extra.read_text(encoding="utf-8")))

    for path, text in pages:
        name = str(path.relative_to(md2pdf.REPO))
        for lang, info, body in FENCE.findall(text):
            if lang == "mermaid" and info.strip():
                ident, _, caption = info.strip().partition(" ")
                kind = KINDS.get(body.split()[0], "?")
                add(catalog, ident, "Object" if "object diagram" in caption else kind, caption, name)
            elif lang == "hcl" and "include=" not in info:
                snippets.append((name, body))
        for ident, caption, target in IMAGE.findall(text):
            add(catalog, ident, "Illustration" if ident[0] == "I" else "Timeline", caption, name)
            if not (path.parent / target).is_file():
                problems.append(f"{name}: missing image {target}")
        prose = FENCE.sub("", text)
        for target in LINK.findall(prose):
            if "://" not in target and not target.startswith("#") and not (path.parent / target.split("#")[0]).exists():
                problems.append(f"{name}: broken link {target}")
        for target in LAB_PATH.findall(prose):
            base = target.split("*")[0].rstrip("/")
            if not (md2pdf.REPO / base).exists() and "NN" not in target and "/dist" not in target:
                problems.append(f"{name}: path does not exist: {target}")

    numbered = [m for m in modules if "appendices" not in m.path.parts]
    for kind, expected in SCHEDULE.items():
        total = sum(m.meta.get("duration", {}).get(kind, 0) for m in numbered)
        if total != expected:
            problems.append(f"schedule: {kind} is {total} min, expected {expected}")
    for m in numbered:
        lab = m.meta.get("duration", {}).get("lab", 0)
        where = "capstone" if m.meta["id"] == "26" else f"lab-{m.meta['id']}"
        if lab and int(m.meta["id"]) > 2 and not (md2pdf.REPO / "labs" / where / "verify.sh").exists():
            problems.append(f"module {m.meta['id']}: labs/{where}/verify.sh is missing")

    check_hcl(snippets)
    tables = {"modules": module_table(numbered), "days": day_table(numbered), "diagrams": diagram_table(catalog)}
    text = README.read_text(encoding="utf-8")
    fresh = text
    for key, table in tables.items():
        pattern = re.compile(rf"(<!-- generated:{key} -->\n).*?(<!-- end -->)", re.S)
        if not pattern.search(fresh):
            problems.append(f"README.md: no generated:{key} block")
        fresh = pattern.sub(lambda m, t=table: m.group(1) + t + m.group(2), fresh)
    if fresh != text:
        if "--write" in sys.argv[1:]:
            README.write_text(fresh, encoding="utf-8")
        else:
            problems.append("README.md: generated tables are out of date, run check_docs.py --write")

    print("\n".join(problems) or f"{len(pages)} files, {len(catalog)} diagrams and illustrations, {len(snippets)} HCL snippets: no problem found")
    return 1 if problems else 0


def add(catalog, ident, kind, caption, name) -> None:
    if ident in catalog:
        problems.append(f"{name}: duplicate ID {ident}")
    module = re.search(r"/(\d\d)-", name)
    if module and ident[1:3] != module.group(1):
        problems.append(f"{name}: {ident} belongs to another module")
    catalog[ident] = (kind, caption, name)


def check_hcl(snippets) -> None:
    tofu = os.environ.get("TOFU") or shutil.which("tofu")
    if not tofu:
        problems.append("tofu not found: HCL snippets were not checked")
        return

    def run(item):
        result = subprocess.run([tofu, "fmt", "-check", "-diff", "-"], input=item[1], capture_output=True, text=True)
        return result.returncode, (result.stderr or result.stdout).strip()

    with concurrent.futures.ThreadPoolExecutor(4) as pool:
        for (name, body), (code, output) in zip(snippets, pool.map(run, snippets)):
            if code:
                problems.append(f"{name}: HCL snippet starting with {body.splitlines()[0]!r}: {output}")


def module_table(modules) -> str:
    rows = ["| Module | Title | Day | Lecture | Lab | Slides | Talk slides |", "|---|---|---|---|---|---|---|"]
    total = [0, 0]
    for m in modules:
        d, slides, talk = m.meta.get("duration", {}), len(m.slides), sum(s.talk for s in m.slides)
        total = [total[0] + slides, total[1] + talk]
        rows.append(f"| {m.meta['id']} | [{m.meta['title']}](book/{m.path.name}) | {m.meta.get('day', '-')} | {d.get('lecture', '-')} | {d.get('lab', '-')} | {slides} | {talk or '-'} |")
    rows.append(f"| | **Total** | | **{SCHEDULE['lecture']}** | **{SCHEDULE['lab']}** | **{total[0]}** | **{total[1]}** |")
    return "\n".join(rows) + "\n"


def day_table(modules) -> str:
    rows = ["| Day | Modules | Lecture | Lab | Total |", "|---|---|---|---|---|"]
    for day in sorted({m.meta["day"] for m in modules if "day" in m.meta}):
        mine = [m for m in modules if m.meta.get("day") == day]
        lecture, lab = (sum(m.meta["duration"][k] for m in mine) for k in ("lecture", "lab"))
        rows.append(f"| {day} | {mine[0].meta['id']} to {mine[-1].meta['id']} | {lecture} min | {lab} min | {lecture + lab} min |")
    return "\n".join(rows) + "\n"


def diagram_table(catalog) -> str:
    counts: dict[str, int] = {}
    for kind, _, _ in catalog.values():
        counts[kind] = counts.get(kind, 0) + 1
    rows = [", ".join(f"{n} {k.lower()}" for k, n in sorted(counts.items(), key=lambda i: -i[1])) + f". Total: {len(catalog)}.", "",
            "| ID | Type | Subject |", "|---|---|---|"]
    rows += [f"| {ident} | {catalog[ident][0]} | {catalog[ident][1]} |" for ident in sorted(catalog, key=lambda i: (i[1:], i[0]))]
    return "\n".join(rows) + "\n"


if __name__ == "__main__":
    sys.exit(main())
