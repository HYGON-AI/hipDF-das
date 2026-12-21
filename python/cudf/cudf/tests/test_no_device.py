# Copyright (c) 2026 Hygon Information Technology Co., Ltd.
# Modified by Hygon Information Technology Co., Ltd., 2026.

# SPDX-FileCopyrightText: Copyright (c) 2024-2025, NVIDIA CORPORATION.
# SPDX-License-Identifier: Apache-2.0
import subprocess
import sys
import warnings

import pytest


def test_cudf_import_no_device(monkeypatch):
    with monkeypatch.context() as m:
        m.setenv("CUDA_VISIBLE_DEVICES", "-1")
        output = subprocess.check_call(
            [sys.executable, "-c", "import cudf"],
            cwd="/",
        )
    assert output == 0


@pytest.mark.parametrize(
    "target, label, message",
    [
        ("gfx936", "HCU", "No HCU detected"),
        ("gfx938:sramecc+", "HCU", "No HCU detected"),
        ("gfx942", "HIP/AMD", "No AMD GPU detected"),
    ],
    ids=["gfx936", "gfx938", "gfx942"],
)
def test_no_device_diagnostics(monkeypatch, target, label, message):
    from rmm._cuda import gpu

    from cudf.utils._hcu import hip_platform, is_hcu
    from cudf.utils.gpu_utils import validate_setup

    for key in (
        "RAPIDS_NO_INITIALIZE",
        "CUDF_NO_INITIALIZE",
        "HIPDF_NO_INITIALIZE",
    ):
        monkeypatch.delenv(key, raising=False)
    monkeypatch.setenv("HIPDF_ARCH", target)
    monkeypatch.setattr(gpu, "getDeviceCount", lambda: 0)

    assert hip_platform() == label
    # An actual device takes precedence over a conflicting build target.
    assert is_hcu("gfx936")
    assert not is_hcu("gfx942")
    with pytest.warns(UserWarning, match=f"^{message}$") as caught:
        validate_setup()
    if label == "HCU":
        # Check the source line echoed by the default warning formatter too.
        for warning in caught:
            rendered = warnings.formatwarning(
                warning.message,
                warning.category,
                warning.filename,
                warning.lineno,
            )
            assert "amd" not in rendered.removeprefix(warning.filename).lower()


@pytest.mark.parametrize("dtk", [True, False])
def test_diagnostic_build_targets(monkeypatch, tmp_path, dtk):
    from cudf.utils._hcu import is_hcu

    monkeypatch.delenv("HIPDF_ARCH", raising=False)
    monkeypatch.delenv("CUDF_CMAKE_HIP_ARCHITECTURES", raising=False)
    monkeypatch.setenv("ROCM_PATH", str(tmp_path))
    monkeypatch.setenv("AMDGPU_TARGETS", "gfx936;gfx938")
    assert is_hcu()
    monkeypatch.setenv("AMDGPU_TARGETS", "gfx90a;gfx942")
    assert not is_hcu()

    monkeypatch.setenv(
        "AMDGPU_TARGETS", "gfx906;gfx926;gfx928;gfx936;gfx938;gfx92a"
    )
    if dtk:
        compiler = tmp_path / "aillvm" / "bin" / "clang++"
        compiler.parent.mkdir(parents=True)
        compiler.touch()
    with monkeypatch.context() as m:
        m.setattr("os.path.exists", lambda path: False)
        assert is_hcu() is dtk
