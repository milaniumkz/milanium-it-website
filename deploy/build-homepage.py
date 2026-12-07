#!/usr/bin/env python3
"""Replace the homepage and its assets in the existing static release."""
from io import BytesIO
from pathlib import Path
import hashlib
import re
import zipfile

root = Path(__file__).resolve().parent.parent
archive = root / "deploy/milanium-kz-static.zip"
workflow = root / ".github/workflows/milanium-publish.yml"
source = root / "site"
site_files = {
    "site/" + path.relative_to(source).as_posix(): path.read_bytes()
    for path in sorted(source.rglob("*"))
    if path.is_file()
}

output = BytesIO()
with zipfile.ZipFile(archive) as previous:
    if previous.testzip() is not None:
        raise SystemExit("Current release archive is corrupt")
    with zipfile.ZipFile(output, "w") as release:
        for entry in previous.infolist():
            if entry.filename != "site/index.html" and not entry.filename.startswith("site/assets/"):
                release.writestr(entry, previous.read(entry))
        for name, content in site_files.items():
            release.writestr(name, content, compress_type=zipfile.ZIP_DEFLATED)

bundle = output.getvalue()
digest = hashlib.sha256(bundle).hexdigest()
config, replacements = re.subn(
    r"(?m)^( +digest=)[a-f0-9]{64}$",
    lambda match: match[1] + digest,
    workflow.read_text(),
)
if replacements != 1:
    raise SystemExit("Expected exactly one deployment digest")
archive.write_bytes(bundle)
workflow.write_text(config)
