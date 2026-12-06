"""Check a fixed proof contract against Lean's recorded axiom dependencies."""

import re
import sys
from pathlib import Path

ALLOWED = {"propext", "Classical.choice", "Quot.sound"}
ROOT = Path(__file__).parent
REPORT_PATTERN = re.compile(
    r"^'([^']+)' (?:depends on axioms:\s*\[([^\]]*)\]|does not depend on any axioms)\s*$",
    re.MULTILINE,
)


def require_exact_names(expected, actual, label):
    """Reject missing, unexpected, duplicate or empty declaration lists."""
    if not expected or len(expected) != len(set(expected)):
        raise ValueError("required theorem manifest is empty or contains duplicates")
    if len(actual) != len(set(actual)):
        raise ValueError(f"duplicate declaration in {label}")
    if set(expected) != set(actual):
        missing = sorted(set(expected) - set(actual))
        extra = sorted(set(actual) - set(expected))
        raise ValueError(f"{label}: missing {missing}, unexpected {extra}")


def check(report, *, audit=None, required=None):
    """Verify mandatory declarations and reject unapproved axioms.

    Parameters
    ----------
    report : str
        Standard output from ``lake env lean Audit.lean``.
    audit : str, optional
        Audit source, defaulting to the committed file.
    required : str, optional
        Independently committed declaration manifest. Only supplied by tests.

    Raises
    ------
    ValueError
        A declaration is absent, duplicated, unexpected, or has an unapproved
        axiom dependency.
    """
    if audit is None:
        audit = (ROOT / "Audit.lean").read_text(encoding="utf-8")
    if required is None:
        required = (ROOT / "required-theorems.txt").read_text(encoding="utf-8")
    expected = [
        line.strip() for line in required.splitlines() if line.strip() and not line.startswith("#")
    ]
    names = re.findall(r"^#print axioms (\S+)\s*$", audit, flags=re.MULTILINE)
    require_exact_names(expected, names, "Audit.lean")
    entries = REPORT_PATTERN.findall(report)
    require_exact_names(expected, [name for name, _ in entries], "Lean report")
    for name, axioms in entries:
        found = {item.strip() for item in axioms.split(",") if item.strip()}
        if unexpected := found - ALLOWED:
            raise ValueError(f"{name} depends on unexpected axioms: {sorted(unexpected)}")
    print(f"Audited {len(expected)} mandatory theorem declarations")


if __name__ == "__main__":
    check(Path(sys.argv[1]).read_text(encoding="utf-8"))
