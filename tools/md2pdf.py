#!/usr/bin/env python3
"""Convert the course Markdown into PDF.

Two outputs share one source: "slides" (16:9, slide content only) and
"handbook" (A4, slides, notes, labs, table of contents, page numbers).

Source conventions
  ---                     separates slides (outside code fences)
  ::: notes ... :::       handbook-only text
  <!-- talk -->           marks a slide for the two-hour talk
  ```mermaid D07.1 Title  diagram with its catalog ID and caption
  ```hcl include=PATH block='resource "x" "y"'   snippet from a tested file

Exit codes: 0 success, 1 invalid source or failed rendering, 2 bad usage.
"""
from __future__ import annotations

import argparse
import concurrent.futures
import datetime
import hashlib
import html
import json
import os
import re
import shlex
import shutil
import subprocess
import sys
import tempfile
from dataclasses import dataclass, field
from pathlib import Path

try:
    import yaml
    from markdown_it import MarkdownIt
    from pygments import highlight
    from pygments.formatters import HtmlFormatter
    from pygments.lexers import get_lexer_by_name
    from pygments.util import ClassNotFound
except ImportError as err:  # pragma: no cover
    sys.exit(f"missing dependency: {err.name}. Run: pip install -r tools/requirements.txt")

REPO = Path(__file__).resolve().parent.parent
BOOK = REPO / "book"
THEMES = REPO / "tools" / "themes"
CACHE = REPO / "build" / "cache"
TITLE = "Infrastructure as Code with OpenTofu"
SUBTITLE = "Internals, Security, and Delivery"
RENDERER = "4"  # Bump it when the diagram pipeline changes.

MERMAID_CONFIG = {
    "theme": "base",
    # WeasyPrint does not render foreignObject, so labels must be SVG text.
    "htmlLabels": False,
    "flowchart": {"htmlLabels": False, "curve": "basis", "padding": 12},
    "class": {"htmlLabels": False},
    "sequence": {"mirrorActors": False, "messageMargin": 26, "boxMargin": 10, "boxTextMargin": 4, "height": 42, "messageFontSize": 15, "actorFontSize": 15, "noteFontSize": 14},
    "themeVariables": {
        "fontFamily": "DejaVu Sans, sans-serif", "fontSize": "15px",
        "primaryColor": "#eaf1f6", "primaryBorderColor": "#2b5d7d", "primaryTextColor": "#14212b",
        "secondaryColor": "#f6efe0", "tertiaryColor": "#f7f9fa", "lineColor": "#44596a",
        "clusterBkg": "#f7f9fa", "clusterBorder": "#8aa0b0", "edgeLabelBackground": "#ffffff",
        "noteBkgColor": "#fbf3d9", "noteBorderColor": "#b8953a",
        "cScale0": "#2b5d7d", "cScale1": "#8a5a12", "cScale2": "#3f6b4a", "cScale3": "#6a4a7d",
        "cScaleLabel0": "#ffffff", "cScaleLabel1": "#ffffff", "cScaleLabel2": "#ffffff", "cScaleLabel3": "#ffffff",
    },
    "themeCSS": ".edgeLabel rect, .edgeLabel .background, .labelBkg {opacity: 1 !important; fill: #ffffff !important;}",
}


class SourceError(Exception):
    """A problem in the sources, reported as file:line: message."""

    def __init__(self, path: Path, line: int, message: str):
        shown = path.relative_to(REPO) if path.is_relative_to(REPO) else path
        super().__init__(f"{shown}:{line}: {message}")


@dataclass
class Part:
    kind: str  # "slide" or "notes"
    text: str
    line: int


@dataclass
class Slide:
    parts: list[Part] = field(default_factory=list)
    talk: bool = False


@dataclass
class Module:
    path: Path
    key: str
    meta: dict
    slides: list[Slide]


# --------------------------------------------------------------------------
# Parsing


def load_module(path: Path) -> Module:
    lines = path.read_text(encoding="utf-8").splitlines()
    meta: dict = {}
    start = 0
    if lines and lines[0] == "---":
        try:
            end = lines.index("---", 1)
        except ValueError:
            raise SourceError(path, 1, "front matter is not closed") from None
        meta = yaml.safe_load("\n".join(lines[1:end])) or {}
        start = end + 1
    if "title" not in meta:
        raise SourceError(path, 1, "front matter needs a title")

    slides, slide, buffer = [], Slide(), []
    kind, first, fence = "slide", start + 1, None

    def flush(next_kind: str, next_line: int) -> None:
        nonlocal buffer, kind, first
        if any(text.strip() for text in buffer):
            slide.parts.append(Part(kind, "\n".join(buffer), first))
        buffer, kind, first = [], next_kind, next_line

    for number, text in enumerate(lines[start:], start + 1):
        match = re.match(r"(`{3,})", text)
        if match:
            if fence is None:
                fence = match.group(1)
            elif text.strip() == fence:
                fence = None
        elif fence is None:
            if text == "---":
                if kind == "notes":
                    raise SourceError(path, number, "slide break inside a notes block")
                flush("slide", number + 1)
                if slide.parts:
                    slides.append(slide)
                slide = Slide()
                continue
            if text.strip() == "::: notes":
                flush("notes", number + 1)
                continue
            if text.strip() == ":::":
                if kind != "notes":
                    raise SourceError(path, number, "::: without an open notes block")
                flush("slide", number + 1)
                continue
            if text.strip() == "<!-- talk -->":
                slide.talk = True
                buffer.append("")
                continue
        buffer.append(text)
    if fence:
        raise SourceError(path, len(lines), "code fence is not closed")
    if kind == "notes":
        raise SourceError(path, len(lines), "notes block is not closed")
    flush("slide", 0)
    if slide.parts:
        slides.append(slide)
    return Module(path, "m-" + path.stem, meta, slides)


def inside_repo(path: Path, base: Path, line: int) -> Path:
    resolved = path.resolve()
    if not resolved.is_relative_to(REPO):
        raise SourceError(base, line, f"path leaves the repository: {path}")
    if not resolved.is_file():
        raise SourceError(base, line, f"file not found: {path}")
    return resolved


def included_snippet(options: dict, base: Path, line: int) -> str:
    text = inside_repo(REPO / options["include"], base, line).read_text(encoding="utf-8").rstrip("\n")
    header = options.get("block")
    if not header:
        return text
    lines = text.split("\n")
    for index, current in enumerate(lines):
        if current.startswith(header):
            for end in range(index, len(lines)):
                if lines[end] == "}" or (end == index and current.endswith("}")):
                    return "\n".join(lines[index : end + 1])
    raise SourceError(base, line, f"block not found in {options['include']}: {header}")


# --------------------------------------------------------------------------
# Diagrams


def mermaid_command() -> list[str]:
    if os.environ.get("MERMAID_CLI"):
        return shlex.split(os.environ["MERMAID_CLI"])
    local = REPO / "tools" / "node_modules" / ".bin" / "mmdc"
    found = str(local) if local.exists() else shutil.which("mmdc")
    if not found:
        raise RuntimeError("Mermaid CLI not found. Install @mermaid-js/mermaid-cli, set MERMAID_CLI, or use make pdf-docker.")
    return [found]


class Diagrams:
    """Collects Mermaid sources, then renders the missing ones in parallel."""

    def __init__(self) -> None:
        self.items: dict[Path, tuple[str, Path, int]] = {}

    def add(self, source: str, base: Path, line: int) -> Path:
        seed = json.dumps([RENDERER, MERMAID_CONFIG, source], sort_keys=True)
        target = CACHE / (hashlib.sha256(seed.encode()).hexdigest()[:24] + ".svg")
        self.items[target] = (source, base, line)
        return target

    def render(self, jobs: int) -> None:
        missing = {t: item for t, item in self.items.items() if not t.exists()}
        if not missing:
            return
        CACHE.mkdir(parents=True, exist_ok=True)
        command = mermaid_command()
        # The sandbox flag matters only when Chrome runs as root in a container.
        puppeteer: dict = {"args": ["--no-sandbox"] if hasattr(os, "geteuid") and os.geteuid() == 0 else []}
        chrome = os.environ.get("PUPPETEER_EXECUTABLE_PATH") or next(
            filter(None, map(shutil.which, ("google-chrome", "chromium", "chromium-browser"))), None)
        if chrome:
            puppeteer["executablePath"] = chrome
        with tempfile.TemporaryDirectory(prefix="md2pdf-") as name:
            tmp = Path(name)
            (tmp / "mermaid.json").write_text(json.dumps(MERMAID_CONFIG))
            (tmp / "puppeteer.json").write_text(json.dumps(puppeteer))

            def one(target: Path) -> None:
                source, base, line = missing[target]
                src, out = tmp / (target.stem + ".mmd"), tmp / target.name
                src.write_text(source, encoding="utf-8")
                run = subprocess.run(
                    [*command, "-q", "-p", str(tmp / "puppeteer.json"), "-c", str(tmp / "mermaid.json"),
                     "-b", "transparent", "-i", str(src), "-o", str(out)],
                    capture_output=True, text=True, timeout=120, check=False)
                if run.returncode or not out.exists():
                    detail = (run.stderr or run.stdout).strip().splitlines()
                    raise SourceError(base, line, "invalid diagram: " + " ".join(detail[:4]))
                svg = out.read_text(encoding="utf-8")
                if "<foreignObject" in svg:
                    raise SourceError(base, line, "diagram uses HTML labels that the PDF cannot show")
                partial = target.with_suffix(f".{os.getpid()}.tmp")
                partial.write_text(svg, encoding="utf-8")
                partial.replace(target)

            errors = []
            with concurrent.futures.ThreadPoolExecutor(jobs) as pool:
                for future in concurrent.futures.as_completed([pool.submit(one, t) for t in missing]):
                    if future.exception():
                        errors.append(future.exception())
            if errors:
                raise RuntimeError("\n".join(sorted(map(str, errors))))


# --------------------------------------------------------------------------
# Markdown to HTML


class Renderer:
    def __init__(self, modules: list[Module], diagrams: Diagrams):
        self.included = {m.path.resolve(): m.key for m in modules}
        self.diagrams = diagrams
        self.formatter = HtmlFormatter(cssclass="code", nowrap=False)
        self.md = MarkdownIt("commonmark", {"html": False}).enable(["table", "strikethrough"])
        # Set the rules directly: add_render_rule would rebind them to the renderer.
        self.md.renderer.rules.update(fence=self._fence, image=self._image, link_open=self._link_open)
        self.base, self.offset = REPO, 1

    def html(self, part: Part, path: Path) -> str:
        self.base, self.offset = path, part.line
        tokens = self.md.parse(part.text)
        for token in tokens:  # Inline tokens carry no line of their own.
            for child in token.children or []:
                child.map = token.map
        return self.md.renderer.render(tokens, self.md.options, {})

    def _line(self, token) -> int:
        return self.offset + (token.map[0] if token.map else 0)

    def _fence(self, tokens, index, _options, _env) -> str:
        token, line = tokens[index], self._line(tokens[index])
        language, _, rest = token.info.strip().partition(" ")
        if language == "mermaid":
            match = re.match(r"(D\d\d\.\d)\s+(\S.*)", rest)
            if not match:
                raise SourceError(self.base, line, "a diagram needs an ID and a caption: ```mermaid D07.1 Caption")
            target = self.diagrams.add(token.content, self.base, line)
            return self._figure(target.as_uri(), match.group(1), match.group(2), "diagram")
        try:
            options = dict(item.split("=", 1) for item in shlex.split(rest))
        except ValueError:
            raise SourceError(self.base, line, f"cannot read fence options: {rest}") from None
        content = included_snippet(options, self.base, line) if "include" in options else token.content
        try:
            lexer = get_lexer_by_name(language or "text")
        except ClassNotFound:
            raise SourceError(self.base, line, f"no highlighter for {language!r}") from None
        source = f'<div class="source">{html.escape(options["include"])}</div>' if "include" in options else ""
        return f'<div class="snippet">{source}{highlight(content, lexer, self.formatter)}</div>'

    def _image(self, tokens, index, _options, _env) -> str:
        token = tokens[index]
        path = inside_repo(self.base.parent / token.attrs["src"], self.base, self._line(token))
        name, _, caption = token.content.partition(" ")
        return self._figure(path.as_uri(), name, caption, "illustration")

    @staticmethod
    def _figure(uri: str, name: str, caption: str, kind: str) -> str:
        alt = html.escape(caption, quote=True)
        return (f'<figure class="{kind}" id="fig-{name.lower()}"><img src="{uri}" alt="{alt}">'
                f"<figcaption><b>{html.escape(name)}</b> {html.escape(caption)}</figcaption></figure>")

    def _link_open(self, tokens, index, options, env) -> str:
        token = tokens[index]
        href = str(token.attrs["href"])
        if not re.match(r"[a-z]+:", href) and not href.startswith("#"):
            target = inside_repo(self.base.parent / href.partition("#")[0], self.base, self._line(token))
            if target in self.included:
                token.attrs["href"] = "#" + self.included[target]
            else:  # Not in this PDF: keep the text, drop the dead link.
                del token.attrs["href"]
        return self.md.renderer.renderToken(tokens, index, options, env)


def cover(output_format: str, talk: bool, date: str) -> str:
    label = "Two-hour talk" if talk else {"slides": "Slides", "handbook": "Handbook"}[output_format]
    return (f'<section class="cover"><p class="label">{label}</p><h1 class="nobookmark">{TITLE}</h1>'
            f'<p class="subtitle">{SUBTITLE}</p><p class="meta">Thierry Gayet<br>OpenTofu 1.13.14 baseline<br>{date}</p></section>')


def opener(module: Module) -> str:
    meta, duration = module.meta, module.meta.get("duration") or {}
    facts = []
    if duration:
        facts = [f"Day {meta['day']}", f"Lecture {duration['lecture']} min", f"Lab {duration['lab']} min"]
    number = f'<p class="label">Module {html.escape(str(meta["id"]))}</p>' if str(meta.get("id", "")).isdigit() else '<p class="label">Appendix</p>' if "appendices" in module.path.parts else ""
    goal = f'<p class="goal">{html.escape(meta["goal"])}</p>' if meta.get("goal") else ""
    return (f'<header class="opener" id="{module.key}">{number}<h1>{html.escape(meta["title"])}</h1>{goal}'
            f'<p class="facts">{" · ".join(facts)}</p></header>')


def build_html(modules: list[Module], output_format: str, talk: bool, renderer: Renderer, dense: dict[str, int], date: str) -> tuple[str, list[str]]:
    body, ids = [cover(output_format, talk, date)], []
    if output_format == "handbook":
        entries = "".join(
            f'<li><a href="#{m.key}">{html.escape(((str(m.meta["id"]) + "  ") if m.meta.get("id") else "") + m.meta["title"])}</a></li>'
            for m in modules)
        body.append(f'<nav class="toc"><h1 class="nobookmark">Contents</h1><ol>{entries}</ol></nav>')
    for module in modules:
        chosen = [s for s in module.slides if s.talk or not talk]
        if not chosen:
            continue
        if output_format == "handbook":
            content = "".join(
                f'<div class="{part.kind}">{renderer.html(part, module.path)}</div>' for s in chosen for part in s.parts)
            body.append(f'<article>{opener(module)}{content}</article>')
            continue
        if not talk:
            body.append(f'<section class="slide open">{opener(module)}</section>')
        for index, slide in enumerate(chosen):
            parts = [p for p in slide.parts if p.kind == "slide"]
            if not parts:
                continue
            slide_id = f"{module.key}-s{module.slides.index(slide) + 1}"
            anchor = f' id="{module.key}"' if talk and index == 0 else ""
            ids.append(slide_id)
            content = "".join(renderer.html(p, module.path) for p in parts)
            body.append(f'<section class="slide d{dense.get(slide_id, 0)}" id="{slide_id}">'
                        f'<div{anchor} class="crumb">{html.escape(module.meta["title"])}</div>{content}</section>')
    css = (THEMES / "base.css").read_text() + (THEMES / f"{output_format}.css").read_text() + renderer.formatter.get_style_defs(".code")
    page = (f'<!doctype html><html lang="en-US"><head><meta charset="utf-8"><title>{TITLE}</title>'
            f'<meta name="author" content="Thierry Gayet"><meta name="description" content="{SUBTITLE}">'
            f'<meta name="dcterms.created" content="{date}"><meta name="dcterms.modified" content="{date}">'
            f'<style>{css}</style></head><body>{"".join(body)}</body></html>')
    return page, ids


# --------------------------------------------------------------------------
# PDF


def overflowing(document, ids: list[str]) -> list[str]:
    """Return the slides that need more than one page."""
    pages = {}
    for number, page in enumerate(document.pages):
        for anchor in page.anchors:
            pages.setdefault(anchor, number)
    wanted = set(ids)
    starts = sorted((pages[i], i) for i in wanted if i in pages)
    openers = {n for a, n in pages.items() if a.startswith("m-") and a not in wanted}
    bad = []
    for position, (number, name) in enumerate(starts):
        following = starts[position + 1][0] if position + 1 < len(starts) else len(document.pages)
        following = min([following] + [n for n in openers if n > number])
        if following - number > 1:
            bad.append(name)
    return bad


def build_pdf(modules: list[Module], output_format: str, talk: bool, output: Path, jobs: int) -> None:
    try:
        from weasyprint import HTML
    except (ImportError, OSError) as err:
        raise RuntimeError(f"WeasyPrint is not usable: {err}") from err
    epoch = int(os.environ.get("SOURCE_DATE_EPOCH") or 0) or None
    now = datetime.datetime.fromtimestamp(epoch, datetime.timezone.utc) if epoch else datetime.datetime.now(datetime.timezone.utc)
    date = now.strftime("%Y-%m-%d")
    diagrams = Diagrams()
    dense: dict[str, int] = {}
    for attempt in range(4):
        page, ids = build_html(modules, output_format, talk, Renderer(modules, diagrams), dense, date)
        if attempt == 0:
            diagrams.render(jobs)
        document = HTML(string=page, base_url=str(REPO)).render()
        bad = overflowing(document, ids) if output_format == "slides" else []
        if not bad:
            break
        for name in bad:  # Shrink only the slides that overflow, then retry.
            dense[name] = dense.get(name, 0) + 1
    else:
        raise RuntimeError("these slides do not fit on one page: " + ", ".join(bad))
    output.parent.mkdir(parents=True, exist_ok=True)
    document.write_pdf(str(output), pdf_identifier=hashlib.sha256(page.encode()).digest()[:16])
    shown = output.relative_to(REPO) if output.is_relative_to(REPO) else output
    print(f"{shown}: {len(document.pages)} pages, {output.stat().st_size // 1024} KiB"
          + (f", {len(dense)} slides shrunk to fit" if dense else ""))


def select_modules(arg: str | None) -> list[Module]:
    paths = sorted(BOOK.glob("[0-9][0-9]-*.md"))
    if arg:
        wanted = [item.strip().zfill(2) for item in arg.split(",")]
        known = {p.name[:2]: p for p in paths}
        unknown = [w for w in wanted if w not in known]
        if unknown:
            raise RuntimeError(f"unknown modules: {', '.join(unknown)}")
        return [load_module(known[w]) for w in wanted]
    return [load_module(p) for p in paths + sorted((BOOK / "appendices").glob("*.md"))]


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__.split("\n", 1)[0])
    parser.add_argument("--format", choices=("handbook", "slides"), default="handbook")
    parser.add_argument("--output", type=Path, help="default: build/opentofu-FORMAT.pdf")
    parser.add_argument("--modules", help="comma-separated module numbers, for example 07,09,16")
    parser.add_argument("--talk", action="store_true", help="only slides marked <!-- talk -->")
    parser.add_argument("--check", action="store_true", help="parse everything and render diagrams, write no PDF")
    parser.add_argument("--jobs", type=int, default=min(6, os.cpu_count() or 1), help="parallel diagram renderers")
    args = parser.parse_args()
    if args.talk and args.format != "slides":
        parser.error("--talk needs --format slides")
    try:
        modules = select_modules(args.modules)
        if args.talk or (args.format == "slides" and not args.modules):
            modules = [m for m in modules if "appendices" not in m.path.parts]
        if args.check:
            diagrams = Diagrams()
            build_html(modules, "handbook", False, Renderer(modules, diagrams), {}, "")
            diagrams.render(args.jobs)
            print(f"{len(modules)} files and {len(diagrams.items)} diagrams are valid")
            return 0
        output = (args.output or REPO / "build" / f"opentofu-{args.format}.pdf").resolve()
        build_pdf(modules, args.format, args.talk, output, args.jobs)
    except (SourceError, RuntimeError, yaml.YAMLError) as err:
        print(f"error: {err}", file=sys.stderr)
        return 1
    return 0


if __name__ == "__main__":
    sys.exit(main())
