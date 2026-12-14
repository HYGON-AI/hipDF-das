# SPDX-License-Identifier: Apache-2.0
"""Select tests from the merge commit relative to its first parent. Emit only fixed job and suite names."""

import json
import subprocess
import sys
from pathlib import PurePosixPath


def plan(paths, both=False):
    targets = ["gfx938"]
    suites = set()
    hcu = both
    for path in paths:
        file = PurePosixPath(path)
        if path.startswith(("docs/", "img/")) or file.suffix.lower() in {".md", ".rst"}:
            continue
        if file.name in {"LICENSE", "NOTICE.txt"}:
            continue
        hcu = True
        if (
            path.startswith(("cpp/include/", "cmake/", "cpp/cmake/", "ci/", ".github/workflows/"))
            or file.name in {"CMakeLists.txt", "build.sh", "VERSION", "RAPIDS_BRANCH", "versions.json"}
            or file.suffix == ".cmake"
            or "gfx936" in path or "gfx938" in path
        ):
            both = True
        if "join" in path and path.startswith(("cpp/src/", "cpp/include/", "cpp/tests/")):
            suites.add("join")
        if "parquet" in path and path.startswith(("cpp/src/", "cpp/include/", "cpp/tests/")):
            suites.add("parquet")
        if path.startswith("cpp/benchmarks/"):
            suites.add("benchmarks")
        if path.startswith("python/") or path == "pyproject.toml":
            suites.add("python")
            for package in ("cudf_polars", "dask_cudf"):
                if path.startswith(f"python/{package}/"):
                    suites.add(package)
    if both:
        targets.append("gfx936")
    return hcu, targets, sorted(suites)


if __name__ == "__main__":
    both = "--both" in sys.argv
    paths = []
    if not both:
        changes = subprocess.check_output(
            ["git", "diff", "--no-renames", "--name-only", "-z", "HEAD^1", "HEAD"]
        )
        paths = [p.decode(errors="surrogateescape") for p in changes.split(b"\0") if p]
        # Architecture guards can also change inside otherwise generic files.
        both = bool(
            subprocess.check_output(
                ["git", "diff", "--name-only", "-G(gfx93[68]|GFX93[68]|CUDF_HCU_ARCH)",
                 "HEAD^1", "HEAD", "--", "cpp/src", "cpp/tests"]
            )
        )
    hcu, targets, suites = plan(paths, both=both)
    print(f"hcu={str(hcu).lower()}")
    print(f"targets={json.dumps(targets)}")
    print(f"suites={' '.join(suites)}")
