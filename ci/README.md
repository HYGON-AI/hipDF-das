# hipDF pull request checks

[Quality Gate](../.github/workflows/quality-gate.yml) runs the shared HYGON-AI
checks on PRs targeting any branch. [HCU CI](../.github/workflows/hipdf-pr.yml)
runs on same-repository PR updates or manual dispatch. For a fork, review the
workflow and code before applying `ready hcu` with write access. Remove and
reapply it after each new commit. Require fork workflow approval in repository
settings and use isolated disposable runners without persistent credentials.

The build pool compiles gfx938 and gfx936. The single-card pool selects one
archive using rocminfo, checks hipdf-smoke and runs core plus Join and Parquet
regressions. Both jobs use the same absolute installation path. See the
[build and test commands](../.agents/skills/build-hipdf-hcu/SKILL.md).

JUnit XML is retained for 14 days, including partial results on failure.
The report job counts CTest targets and individual fixed regressions.
The [PR reporter](../.github/workflows/hcu-pr-report.yml) runs from the
default branch after merge and updates a single comment per PR.

The standalone selector in hcu-plan.py can still be used locally.
The following settings apply to direct invocations of test-hcu.sh.

Optional settings:

- DTK defaults to /opt/dtk. Set GCC_INSTALL_DIR if the compiler cannot locate
  GCC. Supply the matching library paths via LIBRARY_PATH and LD_LIBRARY_PATH.
- HIPDF_CMAKE_INIT points to a CMake initial cache file for site-specific
  package locations, CPM overrides and offline dependency paths. The runner
  obtains the Clang resource headers from AICC for both C++ and Python builds.
  No initial cache entry is needed for HIP compiler detection.
- Use a fresh build directory when switching DTK compilers. If a local Arrow
  source cache still contains the old unconditional `__host__` patch, refresh
  that checkout from Arrow 21.0.0 before applying the current patch.
- CMAKE_BUILD_PARALLEL_LEVEL defaults to 8. If available, ccache is used.
- For Python-only PRs, HIPDF_BASE_BUILD_ROOT can point to a read-only
  collection of trusted libcudf build trees. The runner looks for
  `<root>/<PR base SHA>/<architecture>/` with the shared library, CMake
  exports and their dependencies at the original build paths. Without a
  matching build, it compiles libcudf from the checkout. Mixed C++ and Python
  changes always build from source.
- For Python jobs include venv, pytest-timeout, the Python build backends,
  and the project build and test dependencies in the image. Use CMake 3.30.4+
  for the Python packages. HIPDF_PYTHON_CMAKE_ARGS accepts additional
  semicolon-separated CMake arguments for scikit-build. Keep old cudf and
  pylibcudf installations off PYTHONPATH, along with old cudf_polars and
  dask_cudf source trees.

To reproduce the core job from the repository root in that environment:

```bash
work=$(mktemp -d)
TARGET_ARCH=gfx938 bash ci/test-hcu.sh "$work"
```

Preview a selection without a device or compiler using the same temporary directory.

```bash
python3 ci/test_hcu_plan.py
HIPDF_SUITES="GROUPBY_TEST ORC_TEST" bash ci/test-hcu.sh "$work" --plan-only
```

Omit `--plan-only` to run the selected tests. HIPDF_SUITES accepts CTest
target names, `core` (the default), `benchmarks`, `python`, `cudf_polars` and
`dask_cudf`. The aliases `join` and `parquet` select the corresponding full
executable. For a mixed change, combine these names with spaces.
