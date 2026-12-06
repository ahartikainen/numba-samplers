"""Compare a separately built, trusted Lean baseline against this proof project."""

import argparse
import json
import subprocess
from pathlib import Path

ROOT = Path(__file__).resolve().parent
AXIOMS = ("propext", "Classical.choice", "Quot.sound")
# Lake 4.36.0, Lake.Check.primitiveTargets and builtinTargets. These roots
# are required even when a particular theorem does not reference them.
KERNEL_ROOTS = (
    "Quot",
    "Quot.mk",
    "Quot.lift",
    "Quot.ind",
    "Nat.add",
    "Nat.sub",
    "Nat.mul",
    "Nat.pow",
    "Nat.gcd",
    "Nat.div",
    "Nat.mod",
    "Nat.beq",
    "Nat.ble",
    "Nat.land",
    "Nat.lor",
    "Nat.xor",
    "Nat.shiftLeft",
    "Nat.shiftRight",
    "String.ofList",
    "Char.ofNat",
    "List",
    "eagerReduce",
    "Nat",
    "String",
    "String.mk",
    "Char",
    "optParam",
    "autoParam",
    "semiOutParam",
    "outParam",
)


def theorem_names(path: Path) -> list[str]:
    """Read a nonempty inventory of distinct required Lean declarations."""
    names = [
        line.strip()
        for line in path.read_text(encoding="utf-8").splitlines()
        if line.strip() and not line.lstrip().startswith("#")
    ]
    if not names or len(names) != len(set(names)):
        raise ValueError(f"Empty or duplicate theorem inventory: {path}")
    return names


def comparison_config(baseline: Path, solution: Path) -> dict:
    """Keep the frozen names, definitions, dependencies and allowed axioms fixed."""
    if baseline.resolve() == solution.resolve():
        raise ValueError("The challenge must be a separate, trusted baseline project")
    for name in ("lean-toolchain", "lake-manifest.json"):
        if (baseline / name).read_bytes() != (solution / name).read_bytes():
            raise ValueError(f"Baseline and solution {name} differ; review the baseline first")
    names = theorem_names(baseline / "required-theorems.txt")
    missing = set(names) - set(theorem_names(solution / "required-theorems.txt"))
    if missing:
        raise ValueError(f"Baseline theorems removed from the audit: {sorted(missing)}")
    return {
        "challenge_module": "SamplerProofs",
        "solution_module": "SamplerProofs",
        "theorem_names": names,
        # Definition holes would allow changes to the mathematical algorithm.
        "definition_names": [],
        "permitted_axioms": list(AXIOMS),
    }


def export_targets(config: dict) -> list[str]:
    """Return the same explicit roots as the pinned Lake Comparator."""
    return list(dict.fromkeys([*KERNEL_ROOTS, *config["theorem_names"], *AXIOMS]))


def compare(baseline: Path, output: Path, *, solution: Path = ROOT) -> None:
    """Export the trusted baseline and judge the solution in Lake's sandbox."""
    baseline, output, solution = baseline.resolve(), output.resolve(), solution.resolve()
    config = comparison_config(baseline, solution)
    output.mkdir(parents=True, exist_ok=True)
    config_path = output / "comparator.json"
    export_path = output / "baseline.ndjson"
    config_path.write_text(json.dumps(config, indent=2) + "\n", encoding="utf-8")
    print(f"Comparing {len(config['theorem_names'])} frozen declarations", flush=True)
    # The caller builds the immutable Git baseline in its own workspace.
    # This export is trusted challenge input, not a purported solution proof.
    with export_path.open("wb") as stream:
        subprocess.run(
            ["lake", "env", "leanexport", "SamplerProofs", "--", *export_targets(config)],
            cwd=baseline,
            stdout=stream,
            check=True,
        )
    if export_path.stat().st_size == 0:
        raise RuntimeError("The trusted baseline export is empty")
    # Never supply a prebuilt solution export and never disable the sandbox.
    subprocess.run(
        [
            "lake",
            "comparator",
            "--paranoid",
            f"--config={config_path}",
            f"--challenge-from-export={export_path}",
        ],
        cwd=solution,
        check=True,
    )


def main() -> None:
    """Run the frozen-baseline comparison from the command line."""
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("baseline", type=Path, help="Separately built, trusted proofs directory")
    parser.add_argument("output", type=Path, help="Directory for comparator inputs")
    args = parser.parse_args()
    compare(args.baseline, args.output)


if __name__ == "__main__":
    main()
