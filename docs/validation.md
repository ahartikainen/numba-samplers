# Validation and finding weaknesses

Correctness needs several complementary layers. The first release contains
small deterministic regression tests; it is not a statistical certification
framework yet.

1. **Formal specification:** check the assumptions and algebraic statements
   in Lean; add continuous-measure arguments later.
2. **Numerical tests:** verify reverse trajectories, local volume and
   symplecticity via finite-difference Jacobians, second-order integration
   error on the harmonic oscillator, and rejection behavior. These are
   numerical probes, not proofs of exact floating-point reversibility.
3. **Native execution:** verify nopython compilation and that serial versus
   parallel execution gives identical results for the same per-chain seeds.
4. **Stationary transition tests:** start independently from a known
   Gaussian target, apply one independent HMC transition and check whitened
   first and second moments. The fixed thresholds are conservative
   regression guards, not formal p-value calibration or omnibus tests.
5. **Chain tests:** recover a correlated Gaussian's mean and covariance
   using independent chains. Moment tolerances are not substitutes for
   effective sample size, convergence checks or SBC.

## Simulation-based calibration (SBC)

For a Bayesian model, draw theta from its prior, simulate data conditional
on theta, run inference, and rank theta among posterior draws. Under exact
exchangeable posterior draws, including the simulated truth conditional on
that data, the rank is uniform. MCMC autocorrelation can invalidate a naive
uniform-rank test. Use suitable thinning or calibrated procedures and
control simultaneous testing. Include data-dependent quantities such as
log likelihood and random projections, not just marginal parameters.

`validation/gaussian_sbc.py` illustrates the workflow using a conjugate
normal model with known posterior. It also generates an independent exact
posterior reference. MCMC ranks are exploratory; the script does not claim
a formal pass/fail test. No SciPy, ArviZ or Stan dependency is needed.

## Weakness search (planned)

Begin with known distributions, then increase condition number, dimension,
funnel scale, tail heaviness, mode separation and transformation complexity.
Store every failure's target, seed, sampler version and configuration. Use
fresh seeds to confirm discoveries, accounting for the many searches.
Compare against exact or independently validated reference distributions.

Separate objectives: sampling bias, effective sample size per gradient or
second, large energy errors, nonfinite evaluations, reversibility errors,
solver failures, and memory use. A deliberately broken sampler should fail
a relevant test (mutation testing). Useful mutants include omitted
Metropolis correction, wrong momentum covariance, wrong force sign and
omitted metric determinant in RMHMC. No automatic adversarial search or
mutation-testing framework is shipped yet.

## References

- Talts et al. (2018), *Validating Bayesian Inference Algorithms with
  Simulation-Based Calibration*, [arXiv:1804.06788](https://arxiv.org/abs/1804.06788).
- Modrak et al., *Simulation-Based Calibration Checking for Bayesian
  Computation: The Choice of Test Quantities Shapes Sensitivity*,
  [arXiv:2211.02383](https://arxiv.org/abs/2211.02383).
- Gandy and Scott (2020), *Unit Testing for MCMC and Other Monte Carlo
  Methods*, [arXiv:2001.06465](https://arxiv.org/abs/2001.06465).
