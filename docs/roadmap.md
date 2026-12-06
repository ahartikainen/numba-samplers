# Incremental research roadmap

Keep sampler implementations in separate folders. Promote shared code only
when two working algorithms use it. Keep Stan compilation and external
autodiff out of the core sampler repository.

1. Lean-first HMC: verified the conditional exact-arithmetic Markov contract,
   product-volume preservation, fixed/randomized transition invariance,
   rational/Float reference and conditional error bounds. Next discharge the
   Lebesgue/Gaussian specialization, strengthen numerical and RNG contracts,
   and replay identical explicit inputs against Python and Numba. See
   `formal-hmc.md`. Do not optimize the Numba kernels before this review.
2. Strengthen statistical test power and introduce a small stress-testing
   suite, calibrated one-transition tests and mutation testing.
3. Add step-size and fixed diagonal/dense mass adaptation, with adaptation
   frozen before collecting draws. Add NUTS in its own package and formally
   specify trajectory building, stopping, and proposal selection.
4. Add optional first-order native/autodiff backends and compare gradients
   against analytical targets. Keep the existing Python callback contract
   small. Implement exact HVP capability independently of the sampler.
5. Add Monge RMHMC as a separate sampler, beginning with analytical targets
   and a position-dependent metric with fixed trajectory length. Implement
   implicit midpoint and its reference counterpart, with appropriate
   reversible-domain handling and diagnostics.
6. Add SoftAbs diagonal, block and dense metrics only after their smooth
   metric derivative formulas and tests exist. Then generalized leapfrog,
   Lagrangian methods and geometric NUTS as separate algorithms.
7. Expand calibrated simulation experiments and weakness searches, then
   compare against Stan/nuts-rs on a separate PosteriorDB benchmark suite.

## RMHMC design notes for the later implementation

For position q, log density ell and G(q) symmetric positive-definite, the
extended Hamiltonian is

$$\mathcal H(q,p)=-\ell(q)+\tfrac12\log\det G(q)+\tfrac12p^TG(q)^{-1}p.$$

For the preconditioned Monge metric G = B + alpha^2 g g^T, B is fixed
positive-definite, g = grad ell, and s = 1 + alpha^2 g^T B^{-1} g. The
inverse and determinant follow from the rank-one identities. With
v = G^{-1} p, the momentum force is

$$\dot p=g+\alpha^2 H\{(g^Tv)v-B^{-1}g/s\},$$

where H is the log-density Hessian. This requires an HVP, not a full Hessian.
SoftAbs transforms the negative Hessian eigenvalues using lambda*coth(alpha
lambda); evaluate the zero limit analytically and handle near-coincident
eigenvalues with divided-difference limits. Block metrics can still depend
on all coordinates, including hyperparameters outside the block. The
metric force must account for these dependencies.

Ordinary Euclidean leapfrog does not apply to a nonseparable Hamiltonian.
Use an appropriate integrator and a mathematically justified reverse-domain
construction. Reversibility at a numeric tolerance does not certify
volume preservation or detailed balance. Never quietly retry trajectories
with smaller state-dependent steps during sampling. Treat implicit solver
failure, nonfinite derivatives, singular or ill-conditioned metrics,
rounding errors, and poor mixing as explicitly diagnosed cases. Preserve
exact derivative consistency for the Hamiltonian force in the correctness
reference implementation. Numerical HVPs can be evaluated as an
experimental alternative, not claimed equivalent to exact autodiff.

## Reading list

- Girolami and Calderhead (2011), *Riemann manifold Langevin and Hamiltonian
  Monte Carlo methods*, [DOI](https://doi.org/10.1111/j.1467-9868.2010.00765.x).
- Betancourt (2012), *A General Metric for Riemannian Manifold Hamiltonian
  Monte Carlo*, [arXiv:1212.4693](https://arxiv.org/abs/1212.4693).
- Brofos and Lederman (2021), *Evaluating the Implicit Midpoint Integrator
  for Riemannian Hamiltonian Monte Carlo*, [PMLR 139](https://proceedings.mlr.press/v139/brofos21a.html).
- Brofos and Lederman (2021), *On Numerical Considerations for Riemannian
  Manifold Hamiltonian Monte Carlo*, [arXiv:2111.09995](https://arxiv.org/abs/2111.09995).
- Hartmann et al. (2022), *Lagrangian manifold Monte Carlo on Monge patches*,
  [PMLR 151](https://proceedings.mlr.press/v151/hartmann22a.html).
- Lelièvre, Santet and Stoltz, *Unbiasing Hamiltonian Monte Carlo algorithms
  for a general Hamiltonian function*, [arXiv:2303.15918](https://arxiv.org/abs/2303.15918).
- Williams et al. (2024), *Geometric No-U-Turn Samplers*,
  [PMLR 246](https://proceedings.mlr.press/v246/williams24a.html).

These later features are research goals, not shipped implementations.
