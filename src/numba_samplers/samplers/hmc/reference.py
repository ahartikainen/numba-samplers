"""Readable HMC transition kernels; also the source of the Numba kernels.

See ``docs/hmc.md`` for mathematical definitions and proof obligations.
No approximation to the target density is introduced by the metric.
"""

import numpy as np
from numba.extending import register_jitable


@register_jitable
def kinetic_energy(momentum, inverse_mass):
    """Return kinetic energy for a fixed positive diagonal inverse mass.

    Parameters
    ----------
    momentum : ndarray, shape (dimension,)
        Canonical momentum.
    inverse_mass : ndarray, shape (dimension,)
        Diagonal of the inverse momentum covariance.

    Returns
    -------
    float
        One half of the weighted squared momentum norm.
    """
    return 0.5 * np.sum(momentum * inverse_mass * momentum)


@register_jitable
def leapfrog(density, q, p, logp, grad, inverse_mass, step_size, n_steps):
    """Integrate the separable Hamiltonian with a palindromic leapfrog.

    Parameters
    ----------
    density : callable
        Function returning log density and its gradient for a position.
    q, p : ndarray, shape (dimension,)
        Initial position and momentum. Inputs are never modified.
    logp : float
        Log density at ``q``.
    grad : ndarray, shape (dimension,)
        Gradient at ``q``.
    inverse_mass : ndarray, shape (dimension,)
        Fixed positive diagonal of the inverse momentum covariance.
    step_size : float
        Signed, nonzero integration step.
    n_steps : int
        Positive number of leapfrog steps.

    Returns
    -------
    tuple
        Final ``(q, p, logp, gradient, valid)``. If invalid, the final
        intermediate values are diagnostic only and must not be accepted.

    Notes
    -----
    Requires valid initial state and consistent float64 gradients. The
    public sampler validates configuration and initial state. Each kick is
    an exact shear in real arithmetic; rounding is not formally verified.
    """
    q_new = q.copy()
    p_new = p.copy()
    grad_new = grad.copy()
    lp_new = logp
    for _ in range(n_steps):
        p_new += 0.5 * step_size * grad_new
        q_new += step_size * inverse_mass * p_new
        if not np.isfinite(q_new).all() or not np.isfinite(p_new).all():
            return q_new, p_new, -np.inf, grad_new, False
        lp_new, grad_new = density(q_new)
        if grad_new.shape != q.shape:
            raise ValueError("density gradient shape must match the position")
        if not np.isfinite(lp_new) or not np.isfinite(grad_new).all():
            return q_new, p_new, lp_new, grad_new, False
        p_new += 0.5 * step_size * grad_new
        if not np.isfinite(p_new).all():
            return q_new, p_new, lp_new, grad_new, False
    return q_new, p_new, lp_new, grad_new, True


@register_jitable
def transition(density, q, logp, grad, inverse_mass, step_size, n_steps, momentum, uniform):
    """Perform one HMC transition given explicit independent randomness.

    Parameters
    ----------
    density : callable
        Differentiable log-density callback.
    q : ndarray, shape (dimension,)
        Current position.
    logp : float
        Log density at the current position.
    grad : ndarray, shape (dimension,)
        Gradient at the current position.
    inverse_mass : ndarray, shape (dimension,)
        Fixed diagonal inverse momentum covariance.
    step_size : float
        Leapfrog integration step.
    n_steps : int
        Positive number of integration steps.
    momentum : ndarray, shape (dimension,)
        Independent sample from the Gaussian with covariance equal to the
        mass matrix (the reciprocal of ``inverse_mass`` on the diagonal).
    uniform : float
        Independent uniform variate in [0, 1).

    Returns
    -------
    tuple
        ``(position, logp, gradient, accepted, probability, energy_error)``.

    Notes
    -----
    The proposal includes a final momentum flip, making the ideal
    deterministic proposal an involution. Kinetic energy is unchanged by
    that flip; momentum is discarded after the acceptance decision.
    """
    q_new, p_new, lp_new, grad_new, valid = leapfrog(
        density, q, momentum, logp, grad, inverse_mass, step_size, n_steps
    )
    if not valid:
        return q, logp, grad, False, 0.0, np.inf
    p_new = -p_new
    # Difference form avoids subtracting two needlessly large common offsets.
    delta = (logp - lp_new) + (
        kinetic_energy(p_new, inverse_mass) - kinetic_energy(momentum, inverse_mass)
    )
    if not np.isfinite(delta):
        return q, logp, grad, False, 0.0, np.inf
    probability = np.exp(-max(0.0, delta))
    if uniform < probability:
        return q_new, lp_new, grad_new, True, probability, delta
    return q, logp, grad, False, probability, delta


def run_chain(
    density,
    initial,
    inverse_mass,
    step_size,
    min_steps,
    max_steps,
    warmup,
    draws,
    rng,
    divergence_threshold,
):
    """Run one fixed-configuration HMC chain with its own random generator.

    Parameters
    ----------
    density : callable
        Log-density and gradient callback.
    initial : ndarray, shape (dimension,)
        Initial position.
    inverse_mass : ndarray, shape (dimension,)
        Fixed diagonal inverse mass.
    step_size : float
        Fixed positive step size.
    min_steps, max_steps : int
        Inclusive bounds on state-independent uniform trajectory lengths.
    warmup, draws : int
        Discarded and retained iterations. No adaptation is performed.
    rng : numpy.random.Generator
        Generator owned exclusively by this chain.
    divergence_threshold : float
        Flag absolute energy error above this threshold; do not change the
        Metropolis decision for a finite trajectory.

    Returns
    -------
    tuple of ndarray
        Draws, log densities, acceptance flags, probabilities, energy
        errors, divergence flags, and requested integration step counts.
    """
    q = initial.copy()
    logp, grad = density(q)
    if grad.shape != q.shape or not np.isfinite(logp) or not np.isfinite(grad).all():
        raise ValueError(
            "initial position must have finite log density and gradient of matching shape"
        )
    # The target contract requires float64 gradients. Copy the initial value
    # so the chain owns its current gradient, even if it is a view of q.
    grad = grad.copy()
    d = q.size
    positions = np.empty((draws, d), dtype=np.float64)
    lps = np.empty(draws, dtype=np.float64)
    accepted = np.empty(draws, dtype=np.bool_)
    probabilities = np.empty(draws, dtype=np.float64)
    errors = np.empty(draws, dtype=np.float64)
    divergences = np.empty(draws, dtype=np.bool_)
    steps = np.empty(draws, dtype=np.int64)
    momentum_scale = 1.0 / np.sqrt(inverse_mass)
    for i in range(warmup + draws):
        momentum = rng.standard_normal(d) * momentum_scale
        length = min_steps if min_steps == max_steps else rng.integers(min_steps, max_steps + 1)
        u = rng.random()
        q, logp, grad, accept, prob, delta = transition(
            density, q, logp, grad, inverse_mass, step_size, length, momentum, u
        )
        if i >= warmup:
            j = i - warmup
            positions[j] = q
            lps[j] = logp
            accepted[j] = accept
            probabilities[j] = prob
            errors[j] = delta
            divergences[j] = not np.isfinite(delta) or abs(delta) > divergence_threshold
            steps[j] = length
    return positions, lps, accepted, probabilities, errors, divergences, steps
