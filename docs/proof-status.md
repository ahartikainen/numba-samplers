# Proof and implementation status

The mandatory audit checks 90 theorem declarations (including supporting
lemmas) with Lean 4.36.0 and Mathlib v4.36.0. This count is not a measure
of completeness. The principal correctness results are conditional on
explicit hypotheses; a proof of exact arithmetic is not a machine-code
proof of the Float or Numba implementation.

| Claim | Main declarations / files | Status |
|---|---|---|
| Reversibility and involution | HMC.trajectory_reversible, proposal_involutive | Verified |
| Measurable product-volume preservation | HMC/Volume.lean, proposal_preserves | Verified under base-measure hypotheses |
| Metropolis weight symmetry and measure invariance | Common/Metropolis.lean, Common/MeasureMH.lean | Verified; direct invariance |
| Position marginal after momentum refresh | Common/Position.lean | Verified with normalized momentum |
| Concrete fixed-length exact HMC | HMC/Contract.lean, normalized_hmc_contract | Verified under IntegralsValid and measure/measurability hypotheses |
| State-independent randomized lengths | normalized_randomized_hmc_contract | Verified under same hypotheses and normalized length law |
| Rational reference agrees with exact leapfrog | Numerical/FloatCertificate.lean, rational_trajectory_cast | Verified under gradient cast agreement |
| Trajectory numerical error propagation | Numerical/Bounds.lean, trajectory_error_bound | Verified under local residual and Lipschitz bounds |
| Acceptance probability sensitivity | Numerical/Acceptance.lean, probability_lipschitz, acceptance_stable | Verified under supplied error bounds |
| Concrete binary64 errors, overflow and Gaussian example | Numerical/FloatCertificate.lean, HMC/Examples.lean | Kernel-checked examples and sound conditional certificates |
| Resonance counterexample | HMC.resonant_six | Verified rational map identity |
| Lebesgue specialization, Gaussian integral/covariance | -- | Open |
| Separate detailed balance, symplecticity, ergodicity | -- | Open |
| General Float/gradient/energy error bounds, PRNG | -- | Open |
| Refinement to Numba, posterior bias certificate | -- | Open |

See [formal HMC](formal-hmc.md) for readable derivations, assumptions,
implementation steps and remaining obligations. The independent common
`MarkovContract` specifies probability, measurability and invariance.
`required-theorems.txt` locks the required names and the audit refuses
missing, empty, duplicate or unexpected entries, or unapproved axioms.
It does not check all possible theorem-statement changes; review those
and the formal algorithm independently. The independent check and frozen-baseline Comparator are now configured
in GitHub CI; a successful full-library verdict is still pending. See
[verification instructions](../proofs/README.md).

## Recorded verification

Lean 4.36.0 (commit `611c117bfaf7b7ae1cfcf246ce6fba31e8f509e9`) and
Mathlib v4.36.0 (commit `fc4f59e577feb1a4956671bc04ac18aaaf8cd842`)
were run on Linux x86-64 using the checksum-verified offline bundle.
`proofs/lake-manifest.json` locks the exact dependency revisions.

`lake --no-cache --wfail build` completed successfully (4236 jobs).
`lake --no-cache env lean Audit.lean` and `python check_axioms.py`
checked all 90 declarations; the only axioms were standard Lean axioms
`propext`, `Classical.choice`, `Quot.sound`. See the recorded output in
[lean-audit-4.36.0.txt](lean-audit-4.36.0.txt). The demo also ran.
The initial GitHub Lean and Python workflows passed at commit `946d47a`
on 2026-12-06. The expanded workflow runs the original checks plus the
paranoid library check and pinned baseline Comparator. Those additional
checks have not yet passed on GitHub. Proofs apply to the checked source
and assumptions, not later edits.
