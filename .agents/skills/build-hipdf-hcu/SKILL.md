---
name: build-hipdf-hcu
description: 在 Linux HCU 环境编译并安装 hipDF C++，按设备架构验证冒烟结果、运行 core 或指定测试套件并检查 JUnit 报告。
---

# 编译和测试 hipDF

在已配置 DTK、AICC、GCC、CMake、Ninja 和 Python 的 Linux x86_64 环境中，从仓库根目录执行。构建需要访问依赖仓库，测试需要可见的 HCU。

## 双架构构建

```bash
bash cpp/build-hcu.sh 'gfx938;gfx936'
```

脚本下载依赖到 `cpp/build/hcu-cache/`，准备兼容层，依次配置、编译和安装到 `cpp/build/hcu-gfx938/install/` 和 `cpp/build/hcu-gfx936/install/`。中断后在相同环境重跑同一命令。没有匹配设备时会跳过设备冒烟。

## 在测试机验证

在同一个 Bash 会话中执行。以下命令按 `rocminfo` 的设备名称去重。没有支持的设备或存在多种架构时，先检查设备可见性。

```bash
set -eo pipefail
TARGET_ARCH=$(bash ci/hcu-arch.sh)
export TARGET_ARCH
home="$PWD/cpp/build/hcu-$TARGET_ARCH"
(source "$home/install/env.sh" && hipdf-smoke)
```

预期输出为 `hipDF sum(1..1000) = 500500`。跨机器复制时保留原绝对路径和符号链接，包含该架构的安装目录和依赖目录。

## 运行测试

```bash
dep=("$home"/deps-*)
export HIPMM_SOURCE="$dep/hipmm" \
       HIPCOLLECTIONS_SOURCE="$dep/collections" \
       LIBHIPCXX_SOURCE="$dep/libhipcxx"
work="$PWD/cpp/build/hcu-test"
bash ci/test-hcu.sh "$work" --plan-only
bash ci/test-hcu.sh "$work"
```

默认运行 core。若有多个 `deps-*`，请将 `dep` 指向本次构建的依赖目录。预览只打印计划。正式命令退出码为 0 才算通过。在 `$work/reports/` 查看主套件 `ctest.xml` 和固定回归 `JOIN_TEST.xml`、`PARQUET_TEST.xml`。

也可单独选择套件。含 Python 的测试需要提前安装对应构建和测试依赖。

```bash
HIPDF_SUITES="join parquet python" bash ci/test-hcu.sh "$work"
```
