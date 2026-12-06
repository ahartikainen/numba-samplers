import importlib.util
from pathlib import Path

import pytest

SPEC = importlib.util.spec_from_file_location(
    "check_axioms", Path(__file__).resolve().parents[2] / "proofs" / "check_axioms.py"
)
assert SPEC is not None and SPEC.loader is not None
MOD = importlib.util.module_from_spec(SPEC)
SPEC.loader.exec_module(MOD)

REQUIRED = "Contract.main\nContract.bound\n"
AUDIT = "#print axioms Contract.main\n#print axioms Contract.bound\n"
REPORT = "'Contract.main' depends on axioms: [propext, Classical.choice]\n'Contract.bound' does not depend on any axioms\n"


def test_audit_success():
    MOD.check(REPORT, audit=AUDIT, required=REQUIRED)


@pytest.mark.parametrize(
    ("report", "audit", "required"),
    [
        ("", "", REQUIRED),
        ("", "", ""),
        (REPORT, AUDIT, REQUIRED + "Contract.main\n"),
        (REPORT, AUDIT + "#print axioms Contract.main\n", REQUIRED),
        (REPORT + "'Contract.main' does not depend on any axioms\n", AUDIT, REQUIRED),
        (REPORT.splitlines()[0], AUDIT, REQUIRED),
        (REPORT.replace("propext", "sorryAx"), AUDIT, REQUIRED),
        (REPORT + "'Unreviewed.theorem' does not depend on any axioms\n", AUDIT, REQUIRED),
    ],
)
def test_audit_rejects_bad_coverage(report, audit, required):
    with pytest.raises(ValueError):
        MOD.check(report, audit=audit, required=required)
