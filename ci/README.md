# hipDF pull request checks

[hipdf-pr.yml](../.github/workflows/hipdf-pr.yml) checks the PR merge commit.
New commits cancel the previous run for that PR. A manual dispatch runs the
core suite on both targets without a dependency diff.

GitHub-hosted jobs check whitespace in the diff (excluding patch files) and
review dependency changes against existing advisories. Newly added dependencies
with high or critical advisories fail the review. Enable the GitHub dependency
graph and dependency review on the repository. The review only covers packages
GitHub can identify. It does not inspect the contents of a DTK image.

| Change | HCU work |
| --- | --- |
| Only documentation, images under img/, LICENSE or NOTICE.txt | None |
| Regular code | gfx938 Release build, ten CTest targets, three Join regressions and one Parquet regression |
| Architecture guards, public headers, CMake, build tooling or CI | Also run on gfx936 |
| Join or Parquet source, headers or tests | Replace the corresponding focused checks with the complete test executable |
| Python | Build pylibcudf and cudf, test imports, reductions, GroupBy and string matching. Also test Polars or Dask dispatch when those packages change |
| C++ benchmarks | Also compile the benchmark targets. No performance runs |

The ten targets cover columns, tables, reductions, grouping, sorting,
compaction, search, strings, CSV and JSON. gfx938 also runs FILTER_DIRECT_TEST.
See [the selector](hcu-plan.py) and [test entry point](test-hcu.sh).
Logs and JUnit reports are uploaded to GitHub for 14 days, including on
test failure. Temporary build files and reports are removed after upload.

## Runner setup

Use dedicated Linux x64 runners with labels `self-hosted`, `linux`, `x64`,
`hipdf-ephemeral` and either `gfx938` or `gfx936`. These labels only route
jobs. Provision a new isolated VM or equivalent for each job, register it
with `--ephemeral`, then destroy it. PRs can run arbitrary code. Do not
attach a persistent developer machine, host Docker socket, credentials,
shared writable caches or access to private services. Configure approval
for external contributors in repository Actions settings.

Prepare the [AICC build environment](../cpp/dtk-hcu.md) in the runner image.
Expose one matching HCU. Set absolute paths for HIPMM_SOURCE (with the DTK
managed-pool compatibility patch already applied), HIPCOLLECTIONS_SOURCE and
LIBHIPCXX_SOURCE. Include DTK 26.10 with libhiprtc.so.1 and amd_comgr, GCC 13,
CMake, Ninja, Git and Python 3.11+. Optional settings:

- DTK defaults to /opt/dtk. Set GCC_INSTALL_DIR if the compiler cannot locate
  GCC. Supply the matching library paths via LIBRARY_PATH and LD_LIBRARY_PATH.
- HIPDF_CMAKE_INIT points to a CMake initial cache file for site-specific
  package locations, CPM overrides and offline dependency paths.
- CMAKE_BUILD_PARALLEL_LEVEL defaults to 8. If available, ccache is used.
- For Python jobs include venv, pytest-timeout, the Python build backends,
  and the project build and test dependencies in the image. Use CMake 3.30.4+
  for the Python packages. HIPDF_PYTHON_CMAKE_ARGS accepts additional
  semicolon-separated CMake arguments for scikit-build. Keep old cudf and
  pylibcudf installations off PYTHONPATH.

To reproduce the core job from the repository root in that environment:

```bash
work=$(mktemp -d)
TARGET_ARCH=gfx938 bash ci/test-hcu.sh "$work"
```

Set HIPDF_SUITES to a space-separated selection of `join`, `parquet`,
`benchmarks` or `python`. Add `cudf_polars` or `dask_cudf` alongside
`python` to test the corresponding optional package.
