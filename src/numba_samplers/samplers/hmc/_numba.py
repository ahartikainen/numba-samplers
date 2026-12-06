"""Nopython specialization of the readable reference algorithm."""

from numba import njit

from .reference import run_chain

# One source of truth for the transition; no Python calls from the compiled
# chain. Disable fastmath so finite checks and algebra retain IEEE semantics.
run_chain_numba = njit(nogil=True, fastmath=False)(run_chain)
