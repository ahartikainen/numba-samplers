import numpy as np
import pytest

from numba_samplers.backends import gaussian
from numba_samplers.samplers.hmc import sample
from numba_samplers.samplers.hmc._numba import run_chain_numba


@pytest.mark.parametrize("engine", ["reference", "numba"])
def test_shapes_and_lp(engine):
    density = gaussian([0.0, 0.0])
    fit = sample(
        density,
        [[1.0, 0.0], [-1.0, 0.0]],
        step_size=0.25,
        n_steps=(3, 8),
        draws=31,
        warmup=7,
        seed=39,
        engine=engine,
    )
    assert fit.draws.shape == (2, 31, 2)
    assert fit.lp.shape == fit.divergent.shape == fit.accepted.shape == (2, 31)
    np.testing.assert_allclose(fit.lp, -0.5 * np.sum(fit.draws**2, axis=-1))
    assert np.all((fit.n_steps >= 3) & (fit.n_steps <= 8))
    assert not np.array_equal(fit.draws[0], fit.draws[1])
    assert fit.acceptance_rate.shape == (2,)
    if engine == "numba":
        assert run_chain_numba.nopython_signatures


def test_parallel_chains_reproduce_serial():
    density = gaussian([0.0, 0.0])
    settings = dict(step_size=0.24, n_steps=(3, 7), draws=60, seed=45)
    initial = np.zeros((3, 2))
    serial = sample(density, initial, **settings)
    parallel = sample(density, initial, parallel_chains=3, **settings)
    np.testing.assert_array_equal(serial.draws, parallel.draws)
    np.testing.assert_array_equal(serial.n_steps, parallel.n_steps)
    assert not np.array_equal(serial.draws[0], serial.draws[1])


@pytest.mark.parametrize(
    "override",
    [
        {"step_size": 0},
        {"step_size": np.inf},
        {"n_steps": 0},
        {"n_steps": (4, 2)},
        {"draws": 0},
        {"warmup": -1},
        {"inverse_mass": [0]},
        {"inverse_mass": [1, 2]},
        {"parallel_chains": 0},
        {"engine": "unknown"},
    ],
)
def test_invalid_configuration(override):
    settings = dict(step_size=0.1, n_steps=3, draws=1)
    settings.update(override)
    with pytest.raises(ValueError):
        sample(gaussian([0.0]), [0.0], **settings)


def test_initial_domain_validation():
    def density(q):
        return -np.inf, q

    with pytest.raises(ValueError, match="finite"):
        sample(density, [0.0], step_size=0.1, n_steps=3, draws=1, engine="reference")
