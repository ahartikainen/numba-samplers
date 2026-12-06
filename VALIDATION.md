# Validation: Lean-first HMC

## Executed locally

Linux x86-64; Lean 4.36.0, Mathlib v4.36.0, Python 3.13.5, NumPy 2.3.5,
Numba 0.65.1 and Ruff 0.17.6. Offline Lean and source dependencies use
pinned revisions from the previously checksum-verified archive.

- `lake --no-cache --wfail build`: succeeded (4236 jobs).
- `lake --no-cache env lean Audit.lean`: succeeded.
- `python check_axioms.py ../docs/lean-audit-4.36.0.txt`: 90 mandatory
  declarations audited, no unapproved axioms or sorryAx.
- `lake --no-cache env lean --run Demo.lean`: accepted, position 0.500000,
  energy error -0.093750, rounding error <= 1: true.
- `ruff format .`: one file reformatted, 26 unchanged.
- `ruff format --check .`: 27 files already formatted.
- `ruff check .`: passed.
- `python -m pytest -q`: 42 passed in 14.97 s (33 previous Python tests
  and nine audit regression tests).

The original Python/Numba algorithm is unchanged. Earlier baseline
validation included editable installation, a correlated Gaussian example,
and an exploratory SBC smoke test. These are not new sampling experiments.

## Verified scope and limitations

See `docs/formal-hmc.md` and `docs/proof-status.md`. Both fixed-length and
state-independent randomized HMC satisfy the exact-arithmetic Markov
contract with explicit normalization, measure and measurability hypotheses.
The numerical proofs are conditional or concrete binary64 certificates,
not general error guarantees for all models or floating-point execution.
Gaussian normalization/covariance and the Lebesgue specialization remain
open, as do convergence, RNG and refinement to Numba. No universal
floating-point posterior-error bound is claimed.

At the time of the original local validation, independent external
checker/Comparator and GitHub CI had not been executed. No new runtime
dependencies, sampler optimization or external autodiff were added.

## Independent-checking CI update (2026-12-06)

The initial GitHub Lean and Python workflows passed at commit `946d47a`.
The new verification-only update leaves all sampler sources, Lean declarations,
and theorem and axiom inventories unchanged. It adds Linux Bubblewrap
preflight, paranoid library checking, and strict frozen-baseline Comparator
verification, with separate diagnostic artifacts. Python CI retains its
existing Linux/macOS/Windows matrix.

Local testing of the actual Lean 4.36.0 `leanexport` and Comparator used
a minimal theorem `1 + 1 = 2` and a deliberately weakened version `True`.
The mutation was rejected for mismatched theorem statements. Matching
exports reached the kernel-checker stage but failed because the container
denies a fresh `/proc` mount. This was only an export-based smoke test,
not an independent verification of the sampler source. The expanded
GitHub workflow has not yet run. The full HMC offline rebuild was not
required for this verification-only change; the original Lean sources
and recorded 90-declaration audit remain unmodified.

Executed for this update on Linux, Python 3.13.5 and Ruff 0.17.6:

- `ruff format --check .`: 30 files already formatted.
- `ruff check .`: passed.
- `python -m pytest -q`: 49 passed (including seven new baseline checks).
- `bash -n proofs/ci_sandbox.sh`: passed.
- Workflow YAML parsed locally; the GitHub-hosted run remains pending.
