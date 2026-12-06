# Euclidean HMC: mathematical specification and code walkthrough

## Scope and notation

Let the target on R^d have a normalizable density proportional to
`exp(ell(q))`, differentiable on the region of interest. All coordinates
are unconstrained; transformations and their log Jacobians belong in ell.
The current model interface returns ell and its gradient g.

Use a fixed symmetric positive-definite diagonal mass M, which is the
covariance of the momentum, and define C = M^{-1}. The code names the
vector containing the diagonal of C `inverse_mass`.

$$H(q,p) = -\ell(q) + \tfrac12 p^T C p.$$

$$\dot q = C p,\qquad \dot p = g(q).$$

No mass determinant term is needed in the energy difference because M is
constant throughout the trajectory and the sampling run. This would not be
valid for a position-dependent metric.

## 1. Kinetic energy (`kinetic_energy`)

Compute `0.5 * sum(p * inverse_mass * p)`. This is the quadratic form
above. If q has an approximately Gaussian covariance Sigma, a useful dense
inverse mass is Sigma (not its inverse); the current implementation accepts
only the diagonal. For this choice, the quadratic dynamics have similar
frequencies along differently scaled directions.

## 2. Leapfrog (`leapfrog`)

For step size epsilon, the kick/drift/kick update is:

$$p_{1/2}=p+\tfrac\epsilon2 g(q),$$
$$q'=q+\epsilon C p_{1/2},$$
$$p'=p_{1/2}+\tfrac\epsilon2 g(q').$$

1. Copy the initial position, momentum and gradient so the original state
   is available for rejection.
2. Add the half-step gradient to momentum.
3. Drift the position using the fixed inverse mass.
4. Evaluate log density and gradient at the proposed position.
5. Finish the second half-step in momentum.
6. Repeat for exactly L steps; reject invalid numerical evaluations.

The integrator consumes one new log-density/gradient evaluation per step
and retains the current gradient. In real arithmetic it is a second-order
symplectic integrator for sufficiently smooth targets.

### HMC-001: reversal of the leapfrog trajectory

**Assumptions:** force f(q) = epsilon g(q)/2 is a deterministic function of
position and v(p) = epsilon C p is an odd function of momentum.

Let K(q,p) = (q,p+f(q)), D(q,p) = (q+v(p),p), R(q,p) = (q,-p).
One step S = K D K (rightmost map first).

Then K R K = R, because the two kicks cancel after negation, and D R D = R,
because v(-p) = -v(p). Consequently S R S = R by successive cancellation.
Induction gives S^L R S^L = R for each fixed nonnegative integer L.

Formal counterpart: `SamplerProofs.HMC.trajectory_reversible` in
[`Leapfrog.lean`](../proofs/SamplerProofs/HMC/Leapfrog.lean).

### HMC-002: proposal involution

Define T = R S^L. Then T T = R S^L R S^L = R R = identity.

Formal counterpart: `SamplerProofs.HMC.proposal_involutive`.

### HMC-003: volume preservation

For continuously differentiable f and v, the kick and drift have Jacobians

$$D K = \begin{pmatrix}I&0\\ Df&I\end{pmatrix},\qquad
D D = \begin{pmatrix}I&Dv\\0&I\end{pmatrix}.$$

Each triangular block matrix has determinant one. Composition preserves
that determinant. The momentum flip has determinant of absolute value one.
Thus T preserves Lebesgue volume. The result can also be proved directly by
translation invariance of Lebesgue measure and Fubini's theorem for the
shears. The latter argument is now formalized in `HMC/Volume.lean`: the kick, drift,
flip and their compositions preserve a product of sigma-finite translation-
and negation-invariant measures, assuming measurable forces and velocities.
The separate Jacobian/symplecticity argument below is still informal.

For the Hamiltonian force and velocity, Df and Dv are symmetric matrices.
Direct multiplication shows each shear satisfies A^T J A = J, where J is
the canonical symplectic matrix. Their composition is symplectic. The
momentum flip is antisymplectic but volume preserving.

## 3. Metropolis correction (`transition`)

Draw independent p ~ N(0,M), and u ~ Uniform[0,1). Apply the L-step
integrator and the final momentum flip. The energy difference is computed
as

$$\Delta H=\ell(q)-\ell(q')+K(p')-K(p).$$

The final flip does not change kinetic energy. Acceptance probability

$$a=\exp[-\max(0,\Delta H)]=\min(1,e^{-\Delta H}).$$

Accept if u < a, otherwise return the original position, log density and
gradient. A nonfinite trajectory or energy difference returns rejection,
zero probability and infinite error. A large but finite absolute energy
error is flagged as a divergence, without introducing an additional
state-dependent rejection rule.

### MH-001: acceptance weight symmetry

For positive density values a and b,

$$a\min(1,b/a)=\min(a,b)=b\min(1,a/b).$$

Proof: split into the cases b <= a and a <= b. Each product equals the
smaller density. Formal counterpart:
`SamplerProofs.Common.acceptance_weight_symmetric` in
[`Metropolis.lean`](../proofs/SamplerProofs/Common/Metropolis.lean).

### HMC-004: target invariance

On phase space the normalized target is proportional to exp(-H). For a
measurable involutive volume-preserving T, MH-001 makes the accepted flow
symmetric under swapping z and T(z), using the change of variables under T.
The rejected flow is on the diagonal and is symmetric. This proves detailed
balance and invariance of the accept/reject kernel. Momentum refreshment
from its exact conditional N(0,M) also preserves the joint target. Its
q-marginal is the desired posterior, so one HMC transition preserves that
posterior.

This argument assumes an ideal real-arithmetic, well-defined proposal on
the target state space. Invariance alone does not imply irreducibility,
convergence, or efficient exploration. Hard boundaries, nonsmooth or
improper targets, and floating-point invalid-state rejection need separate
analysis. The direct measure-invariance argument is now machine-checked in
`Common/MeasureMH.lean`, `Common/Position.lean` and `HMC/Contract.lean`.
The separate detailed-balance formulation is not yet formalized.

## 4. Chain loop (`run_chain`)

At each iteration:

1. Draw fresh normal momentum scaled by `1 / sqrt(inverse_mass)`.
2. Choose the fixed number of steps or sample the configured inclusive
   range independently of the current state.
3. Draw an independent uniform and execute `transition`.
4. If past the discarded initial iterations, record the accepted or
   repeated position and diagnostics.

A state-independent mixture of invariant kernels is invariant: integrate
the invariance identity for each L against its fixed mixing probability.
This justifies randomized trajectory lengths, not NUTS or other
state-dependent termination. This mixture argument is formally checked in `Common/Mixture.lean` and
`HMC/Randomized.lean`. There is no adaptation in version 0.1.0.

## 5. Public API (`sample`)

The wrapper validates the initial positions, mass vector, step size and
other settings; validates finite initial model output; makes an independent
NumPy `SeedSequence` child generator for each chain; selects the reference
or Numba runner; and assembles chain-major arrays. It compiles the target
and chain before starting worker threads. Each thread owns its state and
random generator. `fastmath=False` avoids intentionally relaxed floating
point transformations. The result is a simple `SampleResult`.

## 6. What remains unproved

The Lean exact-arithmetic algorithm satisfies the common Markov contract
under explicit hypotheses. It is not a proof of the existing Python or
Numba code. The executable Lean Float reference uses a log-uniform threshold
and explicit random inputs; its per-trajectory error bounds are conditional
on residual and Lipschitz bounds, and its rational certificates cover
individual computations. Universal IEEE rounding, Gaussian normalization
and covariance, a concrete Lebesgue specialization, symplecticity,
ergodicity, PRNG correctness and long-run floating-point posterior bias
remain separate obligations. See [formal HMC](formal-hmc.md) and
[proof status](proof-status.md).

## References

- Neal (2011), *MCMC Using Hamiltonian Dynamics*, Handbook of Markov Chain
  Monte Carlo, [arXiv:1206.1901](https://arxiv.org/abs/1206.1901).
- Betancourt (2017), *A Conceptual Introduction to Hamiltonian Monte Carlo*,
  [arXiv:1701.02434](https://arxiv.org/abs/1701.02434).
- Hoffman and Gelman (2014), *The No-U-Turn Sampler*, JMLR 15(47),
  [article](https://jmlr.org/papers/v15/hoffman14a.html).
