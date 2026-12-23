# Copyright (c) 2026 Hygon Information Technology Co., Ltd.
# SPDX-License-Identifier: Apache-2.0
"""Count CTest targets and individual GoogleTest regressions."""

import sys
import xml.etree.ElementTree as ET
from collections import Counter
from pathlib import Path

counts = Counter()
for path in Path(sys.argv[1]).glob("*.xml"):
    if path.stat().st_size > 32 * 1024 * 1024:
        sys.exit("JUnit XML exceeds 32 MiB")
    for case in ET.parse(path).iter("testcase"):
        if case.find("error") is not None:
            counts["errors"] += 1
        elif case.find("failure") is not None:
            counts["failed"] += 1
        elif case.find("skipped") is not None or case.get("status") in ("notrun", "disabled"):
            counts["skipped"] += 1
        else:
            counts["passed"] += 1

if not counts:
    print("No JUnit results produced.")
    sys.exit(1)
print("JUnit (CTest targets + fixed regressions) — "
      f"{counts['passed']} passed, {counts['failed']} failed, "
      f"{counts['errors']} errors, {counts['skipped']} skipped.")
sys.exit(int(not counts["passed"] or counts["failed"] + counts["errors"] > 0))
