"""Configuration, independent random streams, and HMC result assembly."""

from concurrent.futures import ThreadPoolExecutor
from numbers import Integral

import numpy as np
from numba import njit, typeof
from numba.core.registry import CPUDispatcher

from ...common.results import SampleResult
from ._numba import run_chain_numba
from .reference import run_chain


def _integer(value, name, minimum):
    if isinstance(value, (bool, np.bool_)) or not isinstance(value, Integral) or value < minimum:
        raise ValueError(f"{name} must be an integer >= {minimum}")
    return int(value)


def _trajectory_range(n_steps):
    if isinstance(n_steps, tuple):
        if len(n_steps) != 2:
            raise ValueError("n_steps range must contain two integers")
        low, high = (_integer(v, "n_steps", 1) for v in n_steps)
    else:
        low = high = _integer(n_steps, "n_steps", 1)
    if low > high or high >= np.iinfo(np.int64).max:
        raise ValueError("invalid trajectory length range")
    return low, high


def sample(
    density,
    initial,
    *,
    step_size,
    n_steps,
    draws=1000,
    warmup=0,
    inverse_mass=None,
    seed=None,
    engine="numba",
    parallel_chains=1,
    divergence_threshold=1000.0,
):
    """Draw from a differentiable target with fixed-trajectory Euclidean HMC.

    Parameters
    ----------
    density : callable
        ``density(q) -> (logp, gradient)``. A pure, deterministic function
        accepting a contiguous float64 vector and returning a float64
        scalar and same-shaped float64 vector. It must not mutate inputs,
        return mutable shared buffers, or depend on hidden random state.
        Outside its domain it should return nonfinite values. For the
        Numba engine the function must be nopython-compatible.
    initial : array_like, shape (dimension,) or (chains, dimension)
        Initial unconstrained positions. A vector denotes one chain.
    step_size : float
        Fixed positive finite integration step.
    n_steps : int or tuple of int
        Fixed positive trajectory length, or inclusive range. In the latter
        case a length is sampled uniformly, independently of the state.
    draws : int, default 1000
        Number of retained draws per chain, strictly positive.
    warmup : int, default 0
        Number of initial transitions to discard. There is NO adaptation.
    inverse_mass : array_like, shape (dimension,), optional
        Positive finite diagonal of the inverse momentum covariance, not
        the momentum covariance itself. Defaults to ones. For a Gaussian
        with covariance Sigma, inverse_mass = diag(Sigma) is a useful
        diagonal preconditioner.
    seed : int or None, optional
        Seed for NumPy SeedSequence. Each chain gets an independent child
        generator. None uses fresh operating-system entropy.
    engine : {'numba', 'reference'}, default 'numba'
        Compile the complete chain in nopython mode, or run the same source
        algorithm as Python/NumPy. There is no silent object-mode fallback.
    parallel_chains : int, default 1
        Maximum simultaneous chains. Each worker owns its random generator
        and state. The reference engine is intentionally serial.
    divergence_threshold : float, default 1000.0
        Absolute energy error above which to flag a trajectory as divergent.
        This does not introduce additional state-dependent rejection.

    Returns
    -------
    SampleResult
        Unconstrained draws of shape (chains, draws, dimension) and
        chain-major transition diagnostics; no warmup draws are retained.

    Raises
    ------
    ValueError
        Invalid settings, initial position, or incompatible density output.

    Notes
    -----
    This is a fixed-configuration reference implementation, not NUTS or
    an adaptive production sampler. A high acceptance rate alone does not
    establish adequate mixing or convergence.
    """
    if not callable(density):
        raise TypeError("density must be callable")
    if engine not in {"numba", "reference"}:
        raise ValueError("engine must be 'numba' or 'reference'")
    positions = np.array(initial, dtype=np.float64, copy=True, order="C")
    if positions.ndim == 1:
        positions = positions[None, :]
    if positions.ndim != 2 or not positions.size or not np.isfinite(positions).all():
        raise ValueError(
            "initial must have shape (dimension,) or (chains, dimension) and be finite"
        )
    chains, d = positions.shape
    mass = (
        np.ones(d, dtype=np.float64)
        if inverse_mass is None
        else np.array(inverse_mass, dtype=np.float64, copy=True, order="C")
    )
    if mass.shape != (d,) or not np.isfinite(mass).all() or not (mass > 0).all():
        raise ValueError("inverse_mass must be a positive finite vector of matching dimension")
    # Reject inverse masses for which sampling the momentum covariance is
    # already outside representable float64 range.
    with np.errstate(over="ignore", divide="ignore"):
        if not np.isfinite(1.0 / mass).all():
            raise ValueError("inverse_mass has an unrepresentable reciprocal")
    step = float(step_size)
    threshold = float(divergence_threshold)
    if not np.isfinite(step) or step <= 0.0:
        raise ValueError("step_size must be positive and finite")
    if not np.isfinite(threshold) or threshold <= 0.0:
        raise ValueError("divergence_threshold must be positive and finite")
    draws = _integer(draws, "draws", 1)
    warmup = _integer(warmup, "warmup", 0)
    workers = min(chains, _integer(parallel_chains, "parallel_chains", 1))
    low, high = _trajectory_range(n_steps)
    if engine == "reference":
        if workers > 1:
            raise ValueError("reference engine is serial")
        target = getattr(density, "py_func", density)
        runner = run_chain
    else:
        target = (
            density
            if isinstance(density, CPUDispatcher)
            else njit(nogil=True, fastmath=False)(density)
        )
        runner = run_chain_numba
    # Validate the initial evaluation before launching workers. Numba's
    # first call compiles the target; this is outside sampling iterations.
    for q in positions:
        lp, grad = target(q)
        if np.asarray(lp).shape != () or np.asarray(lp).dtype != np.dtype(np.float64):
            raise ValueError("density logp must be a float64 scalar")
        if not isinstance(grad, np.ndarray) or grad.dtype != np.float64 or grad.shape != (d,):
            raise ValueError("density gradient must be a float64 vector of matching dimension")
        if not np.isfinite(lp) or not np.isfinite(grad).all():
            raise ValueError("initial position must have finite log density and gradient")
    seeds = np.random.SeedSequence(seed).spawn(chains)

    def arguments(index):
        rng = np.random.default_rng(seeds[index])
        return target, positions[index], mass, step, low, high, warmup, draws, rng, threshold

    def run(index):
        return runner(*arguments(index))

    # Compile once before starting workers, without consuming any chain RNG.
    if engine == "numba":
        run_chain_numba.compile(tuple(typeof(arg) for arg in arguments(0)))
    if workers == 1:
        output = [run(i) for i in range(chains)]
    else:
        with ThreadPoolExecutor(max_workers=workers) as pool:
            output = list(pool.map(run, range(chains)))
    return SampleResult(*(np.stack(field, axis=0) for field in zip(*output, strict=True)))
