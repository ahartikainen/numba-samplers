import importlib.util
from pathlib import Path

import pytest

SPEC = importlib.util.spec_from_file_location(
    "compare_baseline", Path(__file__).resolve().parents[2] / "proofs" / "compare_baseline.py"
)
assert SPEC is not None and SPEC.loader is not None
MOD = importlib.util.module_from_spec(SPEC)
SPEC.loader.exec_module(MOD)


@pytest.fixture
def projects(tmp_path):
    baseline, solution = tmp_path / "baseline", tmp_path / "solution"
    for project in (baseline, solution):
        project.mkdir()
        (project / "lean-toolchain").write_text("leanprover/lean4:v4.36.0\n")
        (project / "lake-manifest.json").write_text("{}\n")
        (project / "required-theorems.txt").write_text("# reviewed\nHMC.contract\nHMC.bound\n")
    return baseline, solution


def test_frozen_inventory_accepts_new_theorems(projects):
    baseline, solution = projects
    (solution / "required-theorems.txt").write_text("HMC.contract\nHMC.bound\nHMC.new\n")
    config = MOD.comparison_config(baseline, solution)
    assert config["theorem_names"] == ["HMC.contract", "HMC.bound"]
    assert config["definition_names"] == []
    assert set(config["permitted_axioms"]) == {"propext", "Classical.choice", "Quot.sound"}
    targets = MOD.export_targets(config)
    assert set(targets) >= {"Nat.add", "Quot.lift", "HMC.contract", "Classical.choice"}
    assert len(targets) == len(set(targets))


@pytest.mark.parametrize("names", ["", "HMC.contract\nHMC.contract\n", "HMC.contract\n"])
def test_rejects_empty_duplicate_or_removed_solution_names(projects, names):
    baseline, solution = projects
    (solution / "required-theorems.txt").write_text(names)
    with pytest.raises(ValueError):
        MOD.comparison_config(baseline, solution)


@pytest.mark.parametrize("name", ["lean-toolchain", "lake-manifest.json"])
def test_dependency_change_requires_review(projects, name):
    baseline, solution = projects
    (solution / name).write_text("changed\n")
    with pytest.raises(ValueError, match=name):
        MOD.comparison_config(baseline, solution)


def test_cannot_compare_project_to_itself(projects):
    baseline, _ = projects
    with pytest.raises(ValueError, match="separate"):
        MOD.comparison_config(baseline, baseline)
