#!/usr/bin/env bash
# SPDX-License-Identifier: Apache-2.0
# Run in a disposable DTK environment. See ci/README.md for the runner contract.
set -euo pipefail

root=$(cd "$(dirname "$0")/.." && pwd)
work=${1:?Pass a temporary output directory}
mkdir -p "$work/reports"
work=$(cd "$work" && pwd)
build=$work/build
reports=$work/reports
arch=${TARGET_ARCH:-gfx938}
case "$arch" in gfx936|gfx938) ;; *) echo "Unsupported target $arch" >&2; exit 2 ;; esac
suites=" ${HIPDF_SUITES:-} "
selected() { [[ "$suites" == *" $1 "* ]]; }

export ROCM_PATH=${DTK:-/opt/dtk}
export HIP_PATH="$ROCM_PATH/hip"
export PATH="$ROCM_PATH/aillvm/bin:$ROCM_PATH/bin:$PATH"
export CC="$ROCM_PATH/aillvm/bin/clang" CXX="$ROCM_PATH/aillvm/bin/clang++" HIPCXX="$ROCM_PATH/aillvm/bin/clang++"
export HIP_VISIBLE_DEVICES=${HIP_VISIBLE_DEVICES:-0}
export AMDGPU_TARGETS=$arch GPU_TARGETS=$arch CUDF_CMAKE_HIP_ARCHITECTURES=$arch
export RAPIDS_CMAKE_HIP_ARCHITECTURES=$arch JITIFY_DEFAULT_PREPROCESSING_ARCHITECTURES=$arch
export LIBCUDF_KERNEL_CACHE_PATH="$work/jit"
export LD_LIBRARY_PATH="$build:$work/rtc:$ROCM_PATH/lib:$ROCM_PATH/hip/lib:$ROCM_PATH/aillvm/lib:$ROCM_PATH/dcc/lib:/opt/hyhal/lib${LD_LIBRARY_PATH:+:$LD_LIBRARY_PATH}"
export CMAKE_BUILD_PARALLEL_LEVEL=${CMAKE_BUILD_PARALLEL_LEVEL:-8}

: "${HIPMM_SOURCE:?Set HIPMM_SOURCE to the prepared hipMM checkout}"
: "${HIPCOLLECTIONS_SOURCE:?Set HIPCOLLECTIONS_SOURCE to hipCollections-das}"
: "${LIBHIPCXX_SOURCE:?Set LIBHIPCXX_SOURCE to upstream libhipcxx}"
"$CXX" --version
cmake --version
"$ROCM_PATH/bin/rocminfo" > "$work/devices"
grep -Eq "Name:[[:space:]]+$arch([[:space:]:]|$)" "$work/devices" || {
  echo "No $arch device visible on this runner" >&2
  exit 1
}

mkdir -p "$work/rtc" "$work/jit"
g++ -std=c++17 -O2 -shared -fPIC -D__HIP_PLATFORM_AMD__ -I"$ROCM_PATH/include" \
  "$root/cpp/scripts/dtk-gfx938/dtk-rtc.cpp" -Wl,--no-as-needed "$ROCM_PATH/lib/libhiprtc.so.1" \
  -L"$ROCM_PATH/lib" -lamd_comgr -ldl -o "$work/rtc/libhiprtc.so.7"

flags="-DRMM_NO_HIP_MANAGED_POOL_API -mcode-object-version=5"
if [[ -n ${GCC_INSTALL_DIR:-} ]]; then flags+=" --gcc-install-dir=$GCC_INSTALL_DIR"; fi
hip_flags="--rocm-path=$ROCM_PATH --hip-path=$HIP_PATH -include hip/hip_runtime.h $flags"
jit="--gpu-architecture=$arch;--rocm-device-lib-path=$ROCM_PATH/dcc/dccgcn/bitcode"
jit+=";-I$HIPMM_SOURCE/cpp/include;-I$build/_deps/rmm-build/include;-I$LIBHIPCXX_SOURCE/include/libhipcxx"
options=()
if [[ -n ${HIPDF_CMAKE_INIT:-} ]]; then options+=(-C "$HIPDF_CMAKE_INIT"); fi
if command -v ccache >/dev/null; then
  options+=(-DCMAKE_CXX_COMPILER_LAUNCHER=ccache -DCMAKE_HIP_COMPILER_LAUNCHER=ccache)
fi
bench=OFF
if selected benchmarks; then bench=ON; fi
cmake -S "$root/cpp" -B "$build" -G Ninja "${options[@]}" \
  -DCMAKE_BUILD_TYPE=Release -DBUILD_TESTS=ON -DCUDF_BUILD_TESTUTIL=ON \
  -DCUDF_BUILD_STREAMS_TEST_UTIL=ON -DBUILD_BENCHMARKS="$bench" \
  -DCMAKE_C_COMPILER="$CC" -DCMAKE_CXX_COMPILER="$CXX" -DCMAKE_HIP_COMPILER="$HIPCXX" \
  -DCMAKE_HIP_COMPILER_ROCM_ROOT="$ROCM_PATH" -DCMAKE_HIP_ARCHITECTURES="$arch" \
  -DCMAKE_CXX_FLAGS="$flags" -DCMAKE_HIP_FLAGS="$hip_flags" \
  -DCUDF_USE_WARPSIZE_32=OFF -DCUDF_USE_SYSTEM_HIPCOMP=ON -Dhipcomp_DIR="$ROCM_PATH/lib/cmake/hipcomp" \
  -DCPM_cuco_SOURCE="$HIPCOLLECTIONS_SOURCE" -DCPM_rmm_SOURCE="$HIPMM_SOURCE" \
  -DCPM_libhipcxx_SOURCE="$LIBHIPCXX_SOURCE" -DCUDF_DTK_JIT_FLAGS="$jit"

tests=(COLUMN_TEST TABLE_TEST REDUCTIONS_TEST GROUPBY_TEST SORT_TEST STREAM_COMPACTION_TEST
       SEARCH_TEST STRINGS_TEST CSV_TEST JSON_TEST)
targets=(cudf generate_ctest_json cudf_identify_stream_usage_mode_cudf "${tests[@]}" JOIN_TEST PARQUET_TEST)
if selected benchmarks; then targets+=(benchmarks/all); fi
cmake --build "$build" --target "${targets[@]}"

if [[ "$arch" == gfx938 ]]; then tests+=(FILTER_DIRECT_TEST); fi
if selected join; then tests+=(JOIN_TEST); fi
if selected parquet; then tests+=(PARQUET_TEST); fi
pattern=$(IFS='|'; echo "${tests[*]}")
ctest --test-dir "$build" -R "^($pattern)$" --no-tests=error --output-on-failure \
  --timeout 1200 --output-junit "$reports/ctest.xml"

# Use the real test binaries for the narrow regressions. A stale filter must fail CI.
smoke() {
  local target=$1 filter=$2
  "$build/gtests/$target" --gtest_filter="$filter" --gtest_output="xml:$reports/$target.xml"
}
if ! selected join; then smoke JOIN_TEST 'JoinTest.HashJoinSingleWord*'; fi
if ! selected parquet; then smoke PARQUET_TEST 'ParquetChunkedWriterTest.PartitionedHostBuffers'; fi
python3 - "$reports" "${tests[@]}" <<'PY'
import sys
import xml.etree.ElementTree as ET
from pathlib import Path

reports = Path(sys.argv[1])
required = set(sys.argv[2:])
ran = {c.get("name") for c in ET.parse(reports / "ctest.xml").iter("testcase")
       if c.get("status") == "run" and c.find("skipped") is None}
if required - ran:
    sys.exit(f"Missing CTest targets: {required - ran}")
for target, names in {
    "JOIN_TEST": {"HashJoinSingleWordProbe", "HashJoinSingleWordLimitedMemory",
                  "HashJoinSingleWordMultipleMatches"},
    "PARQUET_TEST": {"PartitionedHostBuffers"},
}.items():
    if target not in required:
        passed = {c.get("name") for c in ET.parse(reports / f"{target}.xml").iter("testcase")
                  if c.get("result") == "completed"}
        if names - passed:
            sys.exit(f"Missing {target} regressions: {names - passed}")
PY

if selected python; then
  # Install the PR's extensions against the freshly built libcudf.
  python3 -m venv --system-site-packages "$work/venv"
  source "$work/venv/bin/activate"
  export CMAKE_PREFIX_PATH="$build:$build/_deps/rmm-build:$ROCM_PATH${CMAKE_PREFIX_PATH:+:$CMAKE_PREFIX_PATH}"
  export SKBUILD_CMAKE_ARGS="-Dcudf_DIR=$build;-DCMAKE_HIP_ARCHITECTURES=$arch;-DCMAKE_HIP_COMPILER_ROCM_ROOT=$ROCM_PATH;-DCMAKE_HIP_FLAGS=$hip_flags;-DCMAKE_CXX_FLAGS=$flags;-DCMAKE_CXX_COMPILER_LAUNCHER=$root/cpp/scripts/dtk-gfx938/dtk-cython.py${HIPDF_PYTHON_CMAKE_ARGS:+;$HIPDF_PYTHON_CMAKE_ARGS}"
  cd "$work"
  packages=(pylibcudf cudf)
  files=(cudf/hipdf/tests/test_import.py pylibcudf/tests/test_reduce.py
         cudf/cudf/tests/groupby/test_agg.py cudf/cudf/tests/series/methods/test_contains.py)
  if selected cudf_polars; then packages+=(cudf_polars); files+=(cudf_polars/tests/test_filter.py); fi
  if selected dask_cudf; then packages+=(dask_cudf); files+=(dask_cudf/dask_cudf/tests/test_dispatch.py); fi
  for package in "${packages[@]}"; do
    python -m pip install --no-deps --no-build-isolation --force-reinstall "$root/python/$package"
  done
  python - "$build" <<'PY'
import sys
from pathlib import Path

import cudf
import pylibcudf

for package in (cudf, pylibcudf):
    if not Path(package.__file__).resolve().is_relative_to(Path(sys.prefix).resolve()):
        sys.exit(f"Unexpected installed package: {package.__file__}")
lib = Path(sys.argv[1]) / "libcudf.so"
mapped = {line.split()[-1] for line in Path("/proc/self/maps").read_text().splitlines()
          if "/libcudf.so" in line}
if not mapped or not all(lib.samefile(path) for path in mapped):
    sys.exit(f"Expected {lib}, loaded {mapped}")
PY
  for file in "${files[@]}"; do
    # Import compiled extensions from the installed wheel before the source tree.
    python -m pytest -q --import-mode=append --timeout=240 --tb=short \
      --junitxml="$reports/${file//\//_}.xml" "$root/python/$file"
  done
fi
