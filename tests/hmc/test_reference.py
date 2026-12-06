import numpy as np
import pytest
from numba import njit

from numba_samplers.backends import gaussian
from numba_samplers.samplers.hmc.reference import kinetic_energy, leapfrog, transition


@pytest.mark.parametrize("n_steps", [1, 5, 20])
@pytest.mark.parametrize("compiled", [False, True])
def test_momentum_reversal(n_steps, compiled):
    density = gaussian([1.0, 2.0], [[2.0, 0.6], [0.6, 1.0]])
    integrator = leapfrog
    if compiled:
        density = njit(density)
        integrator = njit(leapfrog)
    q = np.array([0.5, -0.5])
    p = np.array([0.2, -1.5])
    mass = np.array([0.3, 1.2])
    lp, g = density(q)
    initial = q.copy(), p.copy(), g.copy()
    q1, p1, lp1, g1, ok = integrator(density, q, p, lp, g, mass, 0.1, n_steps)
    assert ok
    q2, p2, _, _, ok = integrator(density, q1, -p1, lp1, g1, mass, 0.1, n_steps)
    assert ok
    np.testing.assert_allclose(q2, q, atol=2e-13, rtol=0)
    np.testing.assert_allclose(p2, -p, atol=2e-13, rtol=0)
    for actual, expected in zip((q, p, g), initial, strict=True):
        np.testing.assert_array_equal(actual, expected)


def test_volume_and_symplecticity():
    density = gaussian([0.0, 0.0], [[2.0, 0.6], [0.6, 1.0]])
    mass = np.array([0.3, 1.2])

    def phi(z):
        lp, g = density(z[:2])
        q, p, _, _, valid = leapfrog(density, z[:2], z[2:], lp, g, mass, 0.17, 5)
        assert valid
        return np.concatenate((q, p))

    z = np.array([0.5, -0.5, 0.2, -1.5])
    h = 1e-5
    jac = np.column_stack([(phi(z + h * v) - phi(z - h * v)) / (2 * h) for v in np.eye(4)])
    j = np.block([[np.zeros((2, 2)), np.eye(2)], [-np.eye(2), np.zeros((2, 2))]])
    assert np.linalg.det(jac) == pytest.approx(1.0, abs=1e-8)
    np.testing.assert_allclose(jac.T @ j @ jac, j, atol=1e-8)


def test_second_order_global_error():
    density = gaussian([0.0])
    q = np.array([1.3])
    p = np.array([0.7])
    lp, g = density(q)
    mass = np.ones(1)
    exact = np.array([q[0] * np.cos(1) + p[0] * np.sin(1), p[0] * np.cos(1) - q[0] * np.sin(1)])
    errors = []
    for n in (10, 20, 40):
        q1, p1, _, _, ok = leapfrog(density, q, p, lp, g, mass, 1 / n, n)
        assert ok
        errors.append(np.linalg.norm(np.r_[q1, p1] - exact))
    assert 3.8 < errors[0] / errors[1] < 4.2
    assert 3.8 < errors[1] / errors[2] < 4.2


def test_acceptance_rejection_is_correct():
    density = gaussian([0.0])
    q = np.array([1.0])
    p = np.array([2.0])
    m = np.ones(1)
    lp, g = density(q)
    q1, p1, lp1, g1, valid = leapfrog(density, q, p, lp, g, m, 1.0, 1)
    assert valid
    delta = (lp - lp1) + kinetic_energy(p1, m) - kinetic_energy(p, m)
    assert delta > 0
    probability = np.exp(-delta)
    a = transition(density, q, lp, g, m, 1.0, 1, p, probability / 2)
    r = transition(density, q, lp, g, m, 1.0, 1, p, (1 + probability) / 2)
    assert a[3] and not r[3]
    assert a[4] == pytest.approx(probability)
    assert r[5] == pytest.approx(delta)
    np.testing.assert_array_equal(a[0], q1)
    np.testing.assert_array_equal(a[2], g1)
    np.testing.assert_array_equal(r[0], q)
    np.testing.assert_array_equal(r[2], g)


def test_nonfinite_target_rejects_without_changing_state():
    def density(q):
        if np.abs(q[0]) > 1:
            return -np.inf, np.array([np.nan])
        return -0.5 * q[0] ** 2, -q

    q = np.zeros(1)
    p = np.array([10.0])
    lp, g = density(q)
    actual = transition(density, q, lp, g, np.ones(1), 1.0, 1, p, 0.0)
    np.testing.assert_array_equal(actual[0], q)
    assert not actual[3] and actual[4] == 0 and np.isinf(actual[5])
