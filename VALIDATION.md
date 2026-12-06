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

Independent external checker/Comparator and GitHub CI (including Windows,
macOS and additional Python versions) were not executed. No new runtime
dependencies, sampler optimization or external autodiff were added.
