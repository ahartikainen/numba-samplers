"""Analytical differentiable targets requiring no autodiff package."""

import numpy as np


def gaussian(mean, precision=None):
    """Construct an unnormalized multivariate Gaussian log-density callback.

    Parameters
    ----------
    mean : array_like, shape (dimension,)
        Finite location vector.
    precision : array_like, shape (dimension, dimension), optional
        Symmetric positive-definite inverse covariance. Defaults to identity.

    Returns
    -------
    callable
        A NumPy/Numba-compatible ``density(q) -> (logp, gradient)`` function.
        Both input and gradient are one-dimensional float64 arrays. The
        additive normalization constant is omitted.

    Notes
    -----
    Parameters are copied into an immutable closure. The returned function is
    ordinary Python; the Numba engine compiles it on demand.
    """
    location = np.array(mean, dtype=np.float64, copy=True, order="C")
    if location.ndim != 1 or location.size == 0 or not np.isfinite(location).all():
        raise ValueError("mean must be a nonempty finite vector")
    d = location.size
    matrix = (
        np.eye(d, dtype=np.float64)
        if precision is None
        else np.array(precision, dtype=np.float64, copy=True, order="C")
    )
    if matrix.shape != (d, d) or not np.isfinite(matrix).all():
        raise ValueError("precision must be a finite square matrix matching mean")
    if not np.allclose(matrix, matrix.T, rtol=1e-12, atol=1e-14):
        raise ValueError("precision must be symmetric")
    matrix = np.ascontiguousarray(0.5 * matrix + 0.5 * matrix.T)
    try:
        np.linalg.cholesky(matrix)
    except np.linalg.LinAlgError as exc:
        raise ValueError("precision must be positive definite") from exc
    location.setflags(write=False)
    matrix.setflags(write=False)

    def density(q):
        if q.shape[0] != location.size:
            raise ValueError("position dimension does not match Gaussian mean")
        delta = q - location
        # Explicit matrix-vector product avoids Numba's optional SciPy BLAS
        # dependency. The Python and compiled engines share this definition.
        grad = np.empty_like(delta)
        for i in range(delta.size):
            total = 0.0
            for j in range(delta.size):
                total += matrix[i, j] * delta[j]
            grad[i] = -total
        return 0.5 * np.sum(delta * grad), grad

    return density
