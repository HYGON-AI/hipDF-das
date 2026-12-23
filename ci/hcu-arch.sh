#!/usr/bin/env bash
# Copyright (c) 2026 Hygon Information Technology Co., Ltd.
# SPDX-License-Identifier: Apache-2.0
set -euo pipefail
arch=$("${DTK:-/opt/dtk}/bin/rocminfo" |
  awk '$1 == "Name:" && $2 ~ /^gfx[0-9]/ { sub(/:.*/, "", $2); print $2 }' | sort -u)
case "$arch" in
  gfx936|gfx938) echo "$arch" ;;
  *) echo "Expected one supported HCU architecture, found [$arch]" >&2; exit 1 ;;
esac
