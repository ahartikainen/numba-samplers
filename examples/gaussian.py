"""Run HMC without any external model compiler or autodiff system."""

import numpy as np

from numba_samplers.backends import gaussian
from numba_samplers.samplers.hmc import sample


def main():
    """Draw four chains from a known correlated Gaussian."""
    covariance = np.array([[1.0, 0.6], [0.6, 2.0]])
    density = gaussian([0.0, 0.0], np.linalg.inv(covariance))
    fit = sample(
        density,
        initial=np.zeros((4, 2)),
        step_size=0.25,
        n_steps=(5, 15),
        inverse_mass=np.diag(covariance),
        warmup=500,
        draws=2000,
        parallel_chains=4,
        seed=123,
    )
    print("Draws:", fit.draws.shape)
    print("Acceptance:", fit.acceptance_rate)
    print("Mean:", fit.draws.mean(axis=(0, 1)))
    print("Covariance:\n", np.cov(fit.draws.reshape(-1, 2).T))
    print("Divergence flags:", fit.divergent.sum())


if __name__ == "__main__":
    main()
