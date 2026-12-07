"""Finalize Godot's generated Web PWA for hosting at a Pages subpath."""

import argparse
import json
from pathlib import Path
import re
import shutil
from urllib.parse import urlsplit


def replace_once(source, pattern, replacement):
    source, count = re.subn(pattern, replacement if callable(replacement) else lambda _: replacement, source)
    if count != 1:
        raise ValueError(f"Expected exactly one occurrence of {pattern!r} in the Godot export")
    return source


def prepare(output: Path) -> None:
    worker = output / "index.service.worker.js"
    manifest_path = output / "index.manifest.json"
    html_path = output / "index.html"
    manifest = json.loads(manifest_path.read_text(encoding="utf-8"))
    if manifest["display"] != "standalone" or manifest["start_url"] != "./index.html":
        raise ValueError("Expected a standalone PWA at ./index.html")
    manifest["scope"] = "./"
    # Godot exposes 144, 180 and 512 px icons. Include the 192 px Android icon too.
    source_dir = Path(__file__).parent
    shutil.copyfile(source_dir / "icon-192.png", output / "index.192x192.png")
    if not any(icon["sizes"] == "192x192" for icon in manifest["icons"]):
        manifest["icons"].append({"src": "index.192x192.png", "sizes": "192x192", "type": "image/png"})
    manifest_path.write_text(json.dumps(manifest, indent=2, ensure_ascii=False) + "\n", encoding="utf-8")
    shutil.copyfile(source_dir / "update.js", output / "update.js")

    html = html_path.read_text(encoding="utf-8")
    if not re.search(r"GODOT_THREADS_ENABLED\s*=\s*false\s*;", html):
        raise ValueError("Expected a single-threaded Web build")
    if '<script defer src="./update.js"></script>' not in html:
        html = replace_once(html, r"</head>", '<script defer src="./update.js"></script>\n</head>')
        html_path.write_text(html, encoding="utf-8")

    required = {"index.html", "index.js", "index.pck", "index.wasm", "index.offline.html", "index.manifest.json", "update.js"}
    for icon in manifest["icons"]:
        path = urlsplit(icon["src"])
        if path.scheme or path.netloc or path.path.startswith("/") or ".." in Path(path.path).parts:
            raise ValueError(f"Icon is not relative to the project site: {icon['src']}")
        required.add(path.path)
    for name in required:
        if not (output / name).is_file() or (output / name).stat().st_size == 0:
            raise ValueError(f"Incomplete Web export: missing {name}")
    files = sorted(path.name for path in output.iterdir() if path.is_file() and path != worker and not path.name.startswith("."))
    source = worker.read_text(encoding="utf-8")
    source = replace_once(source, r"const CACHED_FILES = .*;", f"const CACHED_FILES = {json.dumps(files)};")
    source = replace_once(source, r"const CACHEABLE_FILES = .*;", "const CACHEABLE_FILES = [];")
    source = replace_once(source, r"const ENSURE_CROSSORIGIN_ISOLATION_HEADERS = false;", "const ENSURE_CROSSORIGIN_ISOLATION_HEADERS = false;")
    if "// FingerThrow Pages cache rules" not in source:
        # Pages project sites share an origin. Keep caches isolated by worker scope.
        source = replace_once(source, r"const CACHE_PREFIX = ('[^']+');", lambda match: f"const CACHE_PREFIX = {match[1]} + self.registration.scope + '|';")
        source = replace_once(source, r"cache\.addAll\(CACHED_FILES\)", "cache.addAll(CACHED_FILES.map((name) => new Request(new URL(name, self.registration.scope), { cache: 'reload' })))")
        source = replace_once(source, r"let cached = await cache\.match\(event\.request\);", "const atSiteRoot = isNavigate && url.split('?')[0] === self.registration.scope;\n\t\t\tlet cached = await cache.match(atSiteRoot ? 'index.html' : event.request);")
        source = "// FingerThrow Pages cache rules\n" + source
    worker.write_text(source, encoding="utf-8")
    (output / ".nojekyll").touch()
    print(f"PWA checked: precaching {len(files)} local files, including WASM and PCK.")


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("output", type=Path, help="directory containing the Godot index.html export")
    prepare(parser.parse_args().output)
