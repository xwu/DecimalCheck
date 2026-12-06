#!/usr/bin/env python3
"""Install the published decimal128 test corpus for DecimalCheck."""

import argparse
import hashlib
import json
import tarfile
from fnmatch import fnmatchcase
from pathlib import Path
from shutil import copyfile, copyfileobj
from tempfile import TemporaryDirectory
from urllib.request import urlopen
from zipfile import BadZipFile, ZipFile

HERE = Path(__file__).resolve().parent
CORPUS = HERE.parent / "Corpus"
NOTICES = {
    "cairo": "LICENSE.upstream.txt",
    "ibm": "LICENSE.upstream.html",
    "intel": "LICENSE.upstream.txt",
}


def verify(path, sha256):
    digest = hashlib.sha256()
    with path.open("rb") as source:
        for chunk in iter(lambda: source.read(1024 * 1024), b""):
            digest.update(chunk)
    if digest.hexdigest() != sha256:
        raise ValueError(f"SHA-256 mismatch for {path.name}")
    return path


def acquire(archive, archive_dir, stage):
    name = archive["name"]
    if archive_dir is not None:
        return verify(archive_dir / name, archive["sha256"])

    path = stage / name
    errors = []
    for url in archive["urls"]:
        try:
            with urlopen(url, timeout=60) as source, path.open("wb") as target:
                copyfileobj(source, target)
            return verify(path, archive["sha256"])
        except (OSError, ValueError) as error:
            errors.append(f"{url}: {error}")
    raise ValueError("\n".join(errors))


def unpack(path, archive, snapshot):
    files = dict(archive.get("members", {}))
    zipped = path.suffix == ".zip"
    with (ZipFile(path) if zipped else tarfile.open(path)) as source:
        if "glob" in archive:
            names = source.namelist() if zipped else source.getnames()
            matches = [name for name in names if fnmatchcase(name, archive["glob"])]
            if len(matches) != archive["count"]:
                raise ValueError(f"unexpected files in {path.name}")
            files.update((name, name) for name in matches)
        for name, relative in files.items():
            relative = Path(relative)
            if relative.is_absolute() or ".." in relative.parts:
                raise ValueError(f"unexpected member {name}")
            target = snapshot / relative
            target.parent.mkdir(parents=True, exist_ok=True)
            with (source.open(name) if zipped else source.extractfile(name)) as inp:
                with target.open("xb") as out:
                    copyfileobj(inp, out)


def main():
    sources = json.loads((HERE / "corpus_sources.json").read_text())
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--suite", choices=sources, action="append",
                        help="install this suite (repeatable, default: all)")
    parser.add_argument("--archive-dir", type=Path,
                        help="use local archives without downloading")
    parser.add_argument("--destination", type=Path, default=CORPUS,
                        help="install suites here (default: Corpus in the checkout)")
    args = parser.parse_args()
    try:
        destination = args.destination.resolve()
        destination.mkdir(parents=True, exist_ok=True)
        for suite in dict.fromkeys(args.suite or sources):
            target = destination / suite
            notice = CORPUS / suite / NOTICES[suite]
            if destination == CORPUS:
                if target.is_symlink() or not notice.is_file() or set(target.iterdir()) != {notice}:
                    raise FileExistsError(f"expected only {notice} in {target}")
            elif target.exists() or target.is_symlink():
                raise FileExistsError(f"{target} already exists")
            with TemporaryDirectory(dir=destination) as temporary:
                stage = Path(temporary)
                snapshot = stage / suite
                snapshot.mkdir()
                for archive in sources[suite]:
                    path = acquire(archive, args.archive_dir, stage)
                    unpack(path, archive, snapshot)
                if destination == CORPUS:
                    for entry in snapshot.iterdir():
                        entry.rename(target / entry.name)
                else:
                    copyfile(notice, snapshot / notice.name)
                    snapshot.rename(target)
            print(f"Installed {target}")
    except (OSError, ValueError, KeyError, tarfile.TarError, BadZipFile) as error:
        parser.exit(1, f"error: {error}\n")


if __name__ == "__main__":
    main()
