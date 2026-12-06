import importlib.util
import re
from pathlib import Path

import pytest

PROOFS = Path(__file__).resolve().parents[2] / "proofs"
spec = importlib.util.spec_from_file_location("check_axioms", PROOFS / "check_axioms.py")
audit = importlib.util.module_from_spec(spec)
spec.loader.exec_module(audit)


def test_axiom_checker_requires_all_reports_and_rejects_sorry():
    names = re.findall(r"^#print axioms (\S+)$", (PROOFS / "Audit.lean").read_text(), re.M)
    report = "\n".join(
        f"'{name}' depends on axioms: [propext, Classical.choice, Quot.sound]" for name in names
    )
    audit.check(report)
    with pytest.raises(ValueError, match="missing"):
        audit.check("\n".join(report.splitlines()[1:]))
    with pytest.raises(ValueError, match="sorryAx"):
        audit.check(report.replace("propext", "sorryAx"))
