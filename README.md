# DecimalCheck

DecimalCheck checks DecimalAnnex’s `Decimal128` against a corpus sourced from:

* A. Sayed-Ahmed and H.A.H. Fahmy’s Cairo University decimal arithmetic tests
* IBM General Decimal Arithmetic decQuad tests (version 2.62)
* Intel Decimal Floating-Point Math Library tests (version 2.0 Update 5)

Run `Scripts/fetch.py` once to install the pinned corpus files under `Corpus/`.
Before each run, resolve dependencies with a fresh scratch directory to use
the latest commit on DecimalAnnex’s `main` branch.

```sh
Scripts/fetch.py
scratch=$(mktemp -d) &&
  rm -f Package.resolved &&
  swift package --scratch-path "$scratch" resolve &&
  swift run -c release DecimalCheck
```

To install and run just one suite, pass its name to `fetch.py` and `DecimalCheck`.

```sh
Scripts/fetch.py --suite ibm
scratch=$(mktemp -d) &&
  rm -f Package.resolved &&
  swift package --scratch-path "$scratch" resolve &&
  swift run -c release DecimalCheck --suite ibm
```

The [corpus sources](Scripts/corpus_sources.json) manifest lists the file names,
download URLs, and SHA-256 digests for each test suite. If a mirror is
unavailable, pass `--archive-dir /path/to/archives` to use local copies.
To use a custom directory to store and use downloaded test suites, pass
`--destination /path/to/corpus` to `fetch.py` and `/path/to/corpus` as a
positional argument to `DecimalCheck`.

The checker exits unsuccessfully if it finds a mismatch, cannot read a required
file, or finds no test cases in a requested suite. Source errors and skipped
cases count toward the total number of cases but do not cause failure.
