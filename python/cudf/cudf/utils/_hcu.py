# Copyright (c) 2026 Hygon Information Technology Co., Ltd.
# SPDX-License-Identifier: Apache-2.0
"""Choose diagnostic text without initializing a device or changing dispatch."""

import os


def is_hcu(arch=""):
    """Prefer the active architecture, then the build target if no device is visible."""
    target = arch or next(
        (
            os.environ[key]
            for key in (
                "HIPDF_ARCH",
                "CUDF_CMAKE_HIP_ARCHITECTURES",
                "AMDGPU_TARGETS",
                "GPU_TARGETS",
            )
            if os.environ.get(key)
        ),
        "",
    )
    # DTK images can set AMDGPU_TARGETS to a list of build targets.
    # A mixed list does not identify the active platform.
    arches = {
        item.strip().split(":", 1)[0]
        for item in target.replace(",", ";").split(";")
        if item.strip()
    }
    hcu_arches = {"gfx936", "gfx938"}
    if arches and arches <= hcu_arches:
        return True
    if arches and arches.isdisjoint(hcu_arches):
        return False
    return os.path.exists("/dev/mkfd") or os.path.isfile(
        os.path.join(os.environ.get("ROCM_PATH", "/opt/dtk"), "aillvm/bin/clang++")
    )


def hip_platform():
    """Return the platform label used in test skip reasons."""
    return "HCU" if is_hcu() else "HIP/AMD"
