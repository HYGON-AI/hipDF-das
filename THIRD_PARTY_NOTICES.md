# Third-party notices for hipDF-das

## Source provenance

hipDF-das is based on [AMD-Ecosystem/hipDF at `2cc228c`](https://github.com/AMD-Ecosystem/hipDF/commit/2cc228cde4513e6df9768ca00610896136b53f17)
on `amd-develop`. AMD hipDF is derived from NVIDIA RAPIDS cuDF. The
[Apache License 2.0](LICENSE), [AMD MIT notice](NOTICE.txt), and notices
in individual files apply to the respective portions of the source.

The following entries identify third-party code and excerpts already present
at that baseline. Paths are relative to this repository.

| Component | Source locations | License information |
| --- | --- | --- |
| Boost hash combination | [hashing.hpp](cpp/include/cudf/hashing/detail/hashing.hpp) | Two snippets by Daniel James, [BSL-1.0](LICENSES/BSL-1.0.txt) |
| Integer to hexadecimal conversion | [hash_functions.cuh](cpp/include/cudf/hashing/detail/hash_functions.cuh) | Barry Clark, MIT |
| bzip2 decompression | [cpu_unbz2.cpp](cpp/src/io/comp/cpu_unbz2.cpp), [unbz2.hpp](cpp/src/io/comp/unbz2.hpp) | Apache-2.0 and bzip2-1.0.6 |
| Inflate and Base64 | [gpuinflate.cu](cpp/src/io/comp/gpuinflate.cu), [base64_utilities.cpp](cpp/src/io/utilities/base64_utilities.cpp), [base64_utilities.hpp](cpp/src/io/utilities/base64_utilities.hpp) | Apache-2.0 and Zlib |
| Brotli | `brotli_dict.cpp`, `brotli_dict.hpp`, `brotli_tables.hpp`, and `debrotli.cu` in [io/comp](cpp/src/io/comp) | Apache-2.0 and MIT |
| cxxopts | [cxxopts.hpp](cpp/include/cudf_test/cxxopts.hpp) | MIT |
| CMake CUDA toolkit discovery | [FindCUDAToolkit.cmake](cpp/cmake/Modules/FindCUDAToolkit.cmake) | BSD-3-Clause |
| Dask | [Dask integration](python/dask_cudf/dask_cudf) | [BSD-3-Clause notice](python/dask_cudf/dask_cudf/DASK_LICENSE.txt) |

The [gfx936 compilation split](https://github.com/HYGON-AI/hipDF-das/commit/d1b34a5fd3662ee3be105083cff2371177c09fdf)
separates existing row deduplication code from
[`distinct_helpers.cu`](https://github.com/AMD-Ecosystem/hipDF/blob/2cc228cde4513e6df9768ca00610896136b53f17/cpp/src/stream_compaction/distinct_helpers.cu)
into `distinct_helpers_impl.cuh` and three `gfx936_distinct_*.cu` files in
[stream_compaction](cpp/src/stream_compaction). These files retain the
original NVIDIA attribution.

The HCU port also modifies [nvcomp.h](cpp/include/cudf/nvcomp.h) and
[jit_hip_utilities.cpp](cpp/src/utilities/jit_hip_utilities.cpp) for codec
dispatch and device-specific LLVM IR handling. The original AMD MIT notices
remain in those files. Hygon's attribution appears in [NOTICE.txt](NOTICE.txt).

## File provenance for the HCU port

- [The empty Cython module](python/pylibcudf/pylibcudf/libcudf/copying.pyx)
  was introduced in [the upstream pylibcudf setup](https://github.com/HYGON-AI/hipDF-das/commit/d7c0324f6741417f7da8657e4ca0611e81d38ebb).
  It is a zero-byte source entry in [the Cython build](python/pylibcudf/pylibcudf/libcudf/CMakeLists.txt).
  Its contents are identical to the [hipDF baseline](https://github.com/AMD-Ecosystem/hipDF/blob/2cc228cde4513e6df9768ca00610896136b53f17/python/pylibcudf/pylibcudf/libcudf/copying.pyx).
  The [package metadata](python/pylibcudf/pyproject.toml) declares
  `Apache-2.0 AND MIT`. The package LICENSE links to the root [LICENSE](LICENSE).
- [snappy.cuh](cpp/src/io/comp/snappy.cuh) first appeared in
  [the HCU Snappy validation change](https://github.com/HYGON-AI/hipDF-das/commit/7a3719ecfa9df90543aa5ec3615b0de4d79689fe).
  The native decoder and the hipCOMP adapter share its parsing helpers.
  The file retains its AMD notice and Apache-2.0 identifier.
- [dtk-cython.py](cpp/scripts/dtk-gfx938/dtk-cython.py) is a compiler launcher
  introduced in [the DTK port](https://github.com/HYGON-AI/hipDF-das/commit/255db0fbc3363708638e87a6f85e208db460ddcb).
  It checks the Cython generator marker in its input before adapting HIP typedefs.

## HCU compatibility patches

| Source | Local patch | Purpose |
| --- | --- | --- |
| [AMD-Ecosystem/hipMM at `dccfd94`](https://github.com/AMD-Ecosystem/hipMM/tree/dccfd94fc2d513abf3f9f62867e330433f9086e0), Apache-2.0 with AMD MIT contributions | [hipmm_optional_managed_pool.diff](cpp/cmake/thirdparty/patches/hipmm_optional_managed_pool.diff) | Guard managed memory pool APIs missing from DTK 26.10. |
| [Apache Arrow 21.0.0](https://github.com/apache/arrow/tree/apache-arrow-21.0.0), Apache-2.0 | [arrow_fix_constexpr.diff](cpp/cmake/thirdparty/patches/arrow_fix_constexpr.diff), MIT | Restrict the host annotation on the decimal conversion helper to HIP compilation. |
| [ROCm/numba-hip](https://github.com/ROCm/numba-hip) 0.1.6, MIT | [numba-dtk.patch](cpp/scripts/dtk-gfx938/numba-dtk.patch) | Select Clang bindings and resource directories in the optional legacy Python environment. |

## Native build dependencies

[The manifest](cpp/scripts/dtk-hcu/dependencies.txt) pins the repositories,
revisions and archive digests used by the [HCU build](cpp/build-hcu.sh).
[The fetch script](cpp/scripts/dtk-hcu/dependencies.sh) prepares the following
sources in the build directory. It also adjusts the CMake minimum in the
hipMM and rocmds-logger build copies. The build keeps the upstream source
trees separate from this repository.

| Dependency | Revision | License information |
| --- | --- | --- |
| [CPM.cmake](https://github.com/cpm-cmake/CPM.cmake) | v0.40.2 | MIT |
| [ROCmDS-CMake](https://github.com/AMD-Ecosystem/ROCmDS-CMake) | 6e6fd2b | Apache-2.0, AMD MIT contributions |
| [rocmds-logger](https://github.com/AMD-Ecosystem/rocmds-logger) | 69bb17b | Apache-2.0 |
| [hipMM](https://github.com/AMD-Ecosystem/hipMM) | dccfd94 | Apache-2.0, AMD MIT contributions |
| [hipCollections-das](https://github.com/HYGON-AI/hipCollections-das) | be5a544 | Apache-2.0, AMD MIT contributions |
| [Jitify](https://github.com/ROCm/jitify) | c2a9500 | BSD-3-Clause |
| [libhipcxx](https://github.com/ROCm/libhipcxx) | 90b6a2b | Apache-2.0 with LLVM exceptions. See upstream LICENSE.TXT and NOTICE.txt for additional terms, including AMD MIT contributions. |
| [DLPack](https://github.com/dmlc/dlpack) | v0.8 | Apache-2.0 |
| [fmt](https://github.com/fmtlib/fmt) | 11.2.0 | MIT with the upstream binary distribution exception |
| [spdlog](https://github.com/gabime/spdlog) | v1.15.3 | MIT |
| [FlatBuffers](https://github.com/google/flatbuffers) | v24.3.25 | Apache-2.0 |
| [Arrow nanoarrow](https://github.com/apache/arrow-nanoarrow) | 2cfba63 | Apache-2.0 |
| [CRoaring](https://github.com/RoaringBitmap/CRoaring) | v4.3.11 | Apache-2.0 or MIT |
| [BS thread pool](https://github.com/bshoshany/thread-pool) | 097aa71 | MIT |
| [Zstandard](https://github.com/facebook/zstd) | v1.5.7 | BSD-3-Clause or GPL-2.0-only. The HCU build uses the BSD option. |

For distribution of binaries or installed headers, include the applicable
license texts and notices from the actual dependency versions packaged.
