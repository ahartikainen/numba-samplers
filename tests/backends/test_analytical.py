import numpy as np
import pytest
from numba import njit

from numba_samplers.backends import gaussian


def test_gaussian_gradient_and_compilation():
    precision = np.array([[3.0, 0.5], [0.5, 2.0]])
    density = gaussian([1.0, 2.0], precision)
    q = np.array([3.0, 1.0])
    lp, grad = density(q)
    np.testing.assert_allclose(grad, -precision @ (q - [1.0, 2.0]))
    h = 1e-5
    eye = np.eye(2)
    fd = np.array([(density(q + h * v)[0] - density(q - h * v)[0]) / (2 * h) for v in eye])
    np.testing.assert_allclose(grad, fd, rtol=1e-8, atol=1e-8)
    compiled = njit(density)
    actual_lp, actual_grad = compiled(q)
    assert actual_lp == pytest.approx(lp)
    np.testing.assert_allclose(actual_grad, grad)
    assert compiled.nopython_signatures


@pytest.mark.parametrize(
    "matrix", [[[1, 2], [0, 1]], [[1, 2], [2, 1]], [[1]], [[1, 0], [0, np.nan]]]
)
def test_invalid_precision(matrix):
    with pytest.raises(ValueError):
        gaussian([0, 0], matrix)


def test_parameters_are_snapshotted():
    mean = np.array([1.0, 2.0])
    precision = np.eye(2)
    density = gaussian(mean, precision)
    mean[:] = 0
    precision[:] = 0
    lp, grad = density(np.array([1.0, 2.0]))
    assert lp == 0
    np.testing.assert_array_equal(grad, np.zeros(2))
