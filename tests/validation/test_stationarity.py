"""Independent exact starts test a single transition, not chain convergence."""

import numpy as np
import pytest
from numba import njit

from numba_samplers.backends import gaussian
from numba_samplers.samplers.hmc import sample
from numba_samplers.samplers.hmc.reference import transition


@njit(fastmath=False)
def one_step_batch(density, starts, momenta, uniforms, mass, step_size, length):
    results = np.empty_like(starts)
    for i in range(starts.shape[0]):
        lp, grad = density(starts[i])
        results[i] = transition(
            density, starts[i], lp, grad, mass, step_size, length, momenta[i], uniforms[i]
        )[0]
    return results


@pytest.mark.statistical
def test_one_transition_preserves_exact_gaussian():
    rng = np.random.default_rng(74471)
    covariance = np.array([[1.0, 0.6], [0.6, 2.0]])
    mean = np.array([0.5, -1.0])
    mass = np.array([0.8, 1.4])
    n = 20000
    starts = rng.multivariate_normal(mean, covariance, n)
    momenta = rng.standard_normal((n, 2)) / np.sqrt(mass)
    density = njit(gaussian(mean, np.linalg.inv(covariance)))
    samples = one_step_batch(density, starts, momenta, rng.random(n), mass, 0.65, 5)
    # Whiten independently distributed output draws. Fixed conservative
    # thresholds are regression guards, not a proof or a calibrated omnibus test.
    z = np.linalg.solve(np.linalg.cholesky(covariance), (samples - mean).T).T
    np.testing.assert_array_less(np.abs(z.mean(axis=0)), 6 / np.sqrt(n))
    np.testing.assert_array_less(np.abs(z.var(axis=0) - 1), 6 * np.sqrt(2 / n))
    assert abs(np.mean(z[:, 0] * z[:, 1])) < 6 / np.sqrt(n)


@pytest.mark.statistical
def test_chain_recovers_correlated_gaussian():
    covariance = np.array([[1.0, 0.5], [0.5, 2.0]])
    mean = np.array([1.0, -2.0])
    fit = sample(
        gaussian(mean, np.linalg.inv(covariance)),
        np.zeros((4, 2)),
        step_size=0.3,
        n_steps=(5, 14),
        draws=3000,
        warmup=500,
        seed=21009,
        parallel_chains=4,
    )
    samples = fit.draws.reshape(-1, 2)
    np.testing.assert_allclose(samples.mean(axis=0), mean, atol=0.06, rtol=0)
    np.testing.assert_allclose(np.cov(samples.T), covariance, atol=0.12, rtol=0)
    assert np.min(fit.acceptance_rate) > 0.75
    assert not fit.divergent.any()
