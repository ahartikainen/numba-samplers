"""Shared, sampler-independent output containers."""

from dataclasses import dataclass

import numpy as np


@dataclass(frozen=True)
class SampleResult:
    """Posterior draws and transition diagnostics in chain-major layout.

    Attributes
    ----------
    draws : numpy.ndarray, shape (chains, draws, dimension)
        Retained unconstrained positions, including repeated positions on
        rejection. Warmup is excluded.
    lp : numpy.ndarray, shape (chains, draws)
        Unnormalized log density of each retained position.
    accepted : numpy.ndarray, shape (chains, draws)
        Whether each transition accepted its proposal.
    acceptance_probability : numpy.ndarray, shape (chains, draws)
        Metropolis probability; zero for invalid proposals.
    energy_error : numpy.ndarray, shape (chains, draws)
        Proposed minus initial Hamiltonian, even for rejected proposals.
        Positive infinity denotes an invalid trajectory.
    divergent : numpy.ndarray, shape (chains, draws)
        Nonfinite trajectory or absolute energy error above the diagnostic
        threshold. A large but finite error is a flag, not an extra rejection.
    n_steps : numpy.ndarray, shape (chains, draws)
        Requested leapfrog steps for the transition.
    """

    draws: np.ndarray
    lp: np.ndarray
    accepted: np.ndarray
    acceptance_probability: np.ndarray
    energy_error: np.ndarray
    divergent: np.ndarray
    n_steps: np.ndarray

    @property
    def acceptance_rate(self):
        """Return the acceptance fraction for each chain."""
        return self.accepted.mean(axis=1)
