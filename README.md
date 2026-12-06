# DecimalCheck

DecimalCheck checks DecimalAnnex’s `Decimal128` against a corpus sourced from:

* A. Sayed-Ahmed and H.A.H. Fahmy’s Cairo University decimal arithmetic tests
* IBM General Decimal Arithmetic decQuad tests (version 2.62)
* Intel Decimal Floating-Point Math Library tests (version 2.0 Update 5)

For a full run, use the included Python script to fetch the pinned archives and
install test files under `Corpus/`.

```sh
Scripts/fetch.py
swift run -c release --force-resolved-versions DecimalCheck
```

To install and run just one suite, supply the same suite to both commands.

```sh
Scripts/fetch.py --suite ibm
swift run -c release --force-resolved-versions DecimalCheck --suite ibm
```

The [corpus sources](Scripts/corpus_sources.json) manifest lists the file names,
download URLs, and SHA-256 digests for each test suite. If a mirror is
unavailable, pass `--archive-dir /path/to/archives` to use local copies.
To use a custom directory to store and use downloaded test suites, pass
`--destination /path/to/corpus` to `fetch.py` and `/path/to/corpus` as a
positional argument to `DecimalCheck`.

Any difference or source error gives the checker a failing exit status;
an unreadable test file or a requested suite with no test cases also fails.
