# Lean-first Hamiltonian Monte Carlo

## Scope

The mathematical algorithm, executable reference and numerical certificates
are distinct layers. `SamplerProofs/HMC/Contract.lean` is the primary
correctness entry point; it proves the concrete normalized HMC transition
satisfies `Common.MarkovContract`, not that an arbitrary assumed invariant
transition is invariant. The Python/Numba implementation is the previous
baseline, not a verified translation of this new Lean reference.

## Exact algorithm and proof

Use `Vec d = Fin d -> R`, a positive diagonal inverse mass C and a positive
step size epsilon. Let ell be a finite-valued measurable log density and g
be a measurable deterministic force. For Hamiltonian integration g should
be the gradient of ell, but invariance of the corrected shear proposal does
not require this equality. Incorrect gradients can still ruin efficiency.

The phase target is proportional to `exp(ell(q) - K(p))`, with

$$K(p)=\tfrac12\sum_i C_i p_i^2.$$

The base measure m is sigma-finite and invariant under translations and
negation; phase space has measure m x m. Assume the integrals of exp(ell)
and exp(-K) are nonzero and finite. `IntegralsValid` records these four
hypotheses; `normalizer` uses the reciprocal integral. The ideal momentum
law is the normalized quadratic density relative to m. For ordinary
Lebesgue measure this is the diagonal Gaussian with covariance C^{-1};
the specialization and Gaussian moment theorems are not yet discharged.

1. `Algorithm.lean`: compute the half-force f(q) = epsilon g(q)/2 and
   velocity v(p) = epsilon C p. Prove v(-p) = -v(p), kinetic symmetry,
   nonnegativity and measurability.
2. `Leapfrog.lean`: a step is K D K, where K adds f(q) to p and D adds
   v(p) to q. With momentum reversal R, K R K = R and D R D = R.
   Consequently S R S = R, and induction gives S^L R S^L = R.
   The proposal T = R S^L is an involution.
3. `Volume.lean`: fix q and integrate the translated momentum coordinate;
   translation invariance makes the integral unchanged. Fubini gives
   preservation of the product measure. The same proof with p fixed
   establishes drift preservation. Negation invariance proves R preserves
   product measure. Compose these maps to obtain `proposal_preserves`.
4. `MeasureMH.lean`: for a strictly positive finite density rho, use the
   probability measure a(z) delta[T(z)] + (1-a(z)) delta[z], where
   a(z) = min(1,rho(T(z))/rho(z)). Show its measurability and probability
   mass. The accepted density rho(z)a(z) = min(rho(z),rho(T(z)) is
   unchanged by T. Change variables by T (involution and preservation of
   base measure); the integral of the accepted part against a test set is
   unchanged. The rejected part completes rho. The resulting kernel
   preserves the weighted measure. This is a direct invariance proof,
   not a separate full detailed-balance theorem.
5. `Position.lean`: refresh momentum independently from the normalized
   momentum law, execute the phase move, and project onto q. Tonelli and
   the product structure identify the output marginal with the target.
6. `Contract.lean`: prove target probability, measurability of the
   concrete `normalizedHMC`, probability mass one for each transition,
   and equality `target.bind transition = target`. No assumption of the
   desired invariance is used. `normalized_hmc_contract` is the theorem.
7. `Mixture.lean` and `Randomized.lean`: integrate the same identity over
   a countable, state-independent law w(n) on trajectory length n+1.
   If the weights sum to one, the mixture is also a Markov transition
   preserving the target (`normalized_randomized_hmc_contract`). This
   does not justify state-dependent trajectory termination or adaptation.

These theorems assume ideal randomness and exact real arithmetic. They
establish stationarity, not convergence from an arbitrary initial state.
The target has full support in the sense that exp(ell) is strictly positive;
hard boundaries and invalid evaluations are not handled by this theorem.

## Executable reference

`HMC/Executable.lean` defines shared arithmetic kernels for the kick,
drift and final kick, with `real_stepCore_eq` relating the real instance
to the exact step. `floatTrajectory` executes the same structure with
binary64. `floatTransition` takes q, p, inverse mass, step size, step
count, a deterministic density/gradient function and log(U) explicitly.
It checks validity, computes both energies and accepts when

$$\log U < -\max(0,\Delta H).$$

An invalid input or trajectory gets its own status rather than silently
returning a successful sample. The momentum flip need not be materialized
in the returned position, since kinetic energy is even. This reference
neither draws random inputs nor computes their distribution transforms.
It is not a complete executable chain generator.

From `proofs/`, run `lake env lean --run Demo.lean`. The checked Gaussian
example begins at q=1, p=0, C=1, epsilon=1 and takes one step: q'=1/2,
p'=-3/4, energy error -0.09375, accepted. `Examples.lean` verifies the
status and output bits using `decide +kernel`. Overflow rejection is also
checked. The separate exact rational Gaussian resonance map satisfies
S^6=I, demonstrating why fixed trajectories may fail to mix. The latter
is an algebraic example, not a general ergodicity theorem.

## Numerical bounds

`Numerical/Bounds.lean` works with coordinatewise absolute error bounds.
Suppose f and v have Lipschitz constants L and V in the max norm, and
computed kick/drift/kick operations differ from exact evaluations at
computed inputs by residual vectors with max norms at most d1,d2,d3.
If the initial position and momentum errors are each at most e, then
successive errors obey:

- Half momentum: `(1+L)e + d1`.
- Position: `[1+V(1+L)]e + V*d1+d2`.
- Final momentum: `[1+L+L(1+V(1+L))]e + d1+L(V*d1+d2)+d3`.

Take A as the maximum of the two final coefficients and delta as the
maximum of the two final constant terms. One step has error at most
A*e+delta. For equal initial states, `trajectory_error_bound` bounds both
coordinates after n steps by E(n), where E(0)=0 and E(n+1)=A*E(n)+delta.
`budget_closed_identity` proves `(A-1)*E(n)=delta*(A^n-1)`, and `budget_one`
proves E(n)=n*delta when A=1. These conservative bounds are relative to
**exact leapfrog**, not exact continuous Hamiltonian dynamics. They are
conditional on derivative and arithmetic residual bounds; no uniform
bound is assumed for arbitrary user callbacks. `multiply_add_roundoff`
combines two supplied relative arithmetic error inequalities.

`Numerical/Acceptance.lean` proves a(d)=exp(-max(0,d)) is 1-Lipschitz.
An energy-difference error at most eta changes ideal acceptance
probability by at most eta (not counting computation of exp). If the
error bounds for delta H and log U are eD and eU, respectively, and the
exact distance from the acceptance boundary exceeds eD+eU, the
approximate and exact comparisons agree (`acceptance_stable`). A close
comparison does not guarantee agreement in the boundary band.

## Concrete IEEE binary64 certificates

`Numerical/FloatCertificate.lean` decodes finite Float bit patterns via
Lean 4.36's logical model into exact dyadic rationals. A check compares a
computed value against rational arithmetic, rejecting NaN and infinity.
The soundness theorems prove a successful check implies the requested
real-valued bound. The exact rational leapfrog is related to the real
step and trajectory by cast lemmas, assuming the gradient agrees under
casting. This allows per-computation certificates for rational targets;
it is not automatic verification of arbitrary gradients or host floats.

The logical model proves 2^53+1 rounds to the same bits as 2^53+0; the
absolute error bound 1 succeeds and the bound 0 fails. This explicitly
exhibits noninjective arithmetic and the limitation of the real-arithmetic
reversibility proof. The one-step Gaussian trajectory above has zero
error relative to rational leapfrog, as all operations happen to be
binary-exact in that example. The certificates use kernel reduction,
not native_decide or a tolerance-only test on the host runtime.

## Remaining obligations before optimization

- Specialize the invariant base measure to Lebesgue and prove momentum
  normalizability and Gaussian covariance, without relying on hypotheses.
- Prove a separate detailed-balance formulation if useful, symplecticity
  under smoothness conditions, and convergence for selected target classes.
- Establish uniform or local IEEE operation bounds, derivative residuals,
  exceptional-value and energy-evaluation bounds. A certificate for a
  particular calculation is not a universal rounding theorem.
- Verify the random-input law and its implementation (Gaussian momentum,
  uniform/log-uniform and independent trajectory lengths). Analyze finite
  PRNG and acceptance quantization; they are outside the ideal kernel.
- Specify invalid-state handling and a numerical distribution-error
  theorem under appropriate stability/mixing assumptions. No claim of
  exact Float posterior invariance or universal posterior error is made.
- Compare reference and Numba using identical explicit inputs, including
  acceptance decisions, and examine numerical and statistical failures
  before performance work. The correspondence to compiled code remains
  to be established.
