"""Small exploratory SBC example, with exact conjugate-normal reference."""

import argparse

import numpy as np
from numba import njit

from numba_samplers.samplers.hmc import sample


@njit(fastmath=False)
def posterior_density(q):
    """Return the whitened standard-normal posterior and its gradient."""
    return -0.5 * np.sum(q * q), -q


def run(replicates=100, ranks=20, thin=10, seed=103):
    """Compare exploratory HMC ranks with exact posterior reference ranks.

    Parameters
    ----------
    replicates : int
        Number of independent prior-predictive datasets.
    ranks : int
        Number of retained posterior values per dataset.
    thin : int
        Spacing between MCMC values. This does not guarantee independence.
    seed : int
        Master seed.

    Returns
    -------
    tuple of ndarray
        HMC and independent-posterior ranks, each with length replicates.

    Notes
    -----
    The prior is N(0, 1), with y|theta ~ N(theta, 1), so theta|y is
    N(y/2, 1/2). This deliberately whitened one-dimensional example is a
    minimal wiring test, not a challenging SBC benchmark or a test of a
    generic model's data-conditioning implementation.
    """
    if replicates < 1 or ranks < 1 or thin < 1:
        raise ValueError("replicates, ranks and thin must be positive")
    rng = np.random.default_rng(seed)
    hmc = np.empty(replicates, dtype=int)
    exact = np.empty(replicates, dtype=int)
    scale = np.sqrt(0.5)
    for i in range(replicates):
        truth = rng.normal()
        y = truth + rng.normal()
        mean = y / 2.0
        fit = sample(
            posterior_density,
            [0.0],
            step_size=0.35,
            n_steps=(2, 9),
            warmup=100,
            draws=ranks * thin,
            seed=int(rng.integers(0, 2**32)),
        )
        values = mean + scale * fit.draws[0, thin - 1 :: thin, 0]
        hmc[i] = np.count_nonzero(values < truth)
        exact[i] = np.count_nonzero(rng.normal(mean, scale, ranks) < truth)
    return hmc, exact


def main():
    """Print rank histograms without requiring a plotting dependency."""
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--replicates", type=int, default=100)
    parser.add_argument("--ranks", type=int, default=20)
    parser.add_argument("--thin", type=int, default=10)
    parser.add_argument("--seed", type=int, default=103)
    args = parser.parse_args()
    hmc, exact = run(args.replicates, args.ranks, args.thin, args.seed)
    print("Rank histograms (exploratory; no calibrated p-value):")
    print("HMC:  ", np.bincount(hmc, minlength=args.ranks + 1))
    print("Exact:", np.bincount(exact, minlength=args.ranks + 1))


if __name__ == "__main__":
    main()
