# numba-samplers

An experimental collection of sampling algorithms with readable mathematical
specifications, Numba kernels and small formal proof projects. Apache-2.0.

**Status: initial research code, not a production sampler.** The first
algorithm is fixed-trajectory Euclidean Hamiltonian Monte Carlo (HMC). No Stan,
PyStan, JAX, PyTorch, SciPy, ArviZ or external autodiff package is required.
NumPy and Numba are the only direct runtime dependencies. Lean is a separate
development tool and is not imported by Python. The Lean-first reference now includes a machine-checked posterior invariance
contract for fixed and independently randomized trajectory lengths, under
explicit measure and normalizability hypotheses. It includes an executable
binary64 transition, an exact rational leapfrog reference, conditional
trajectory error bounds and concrete floating-point certificates. The 90
mandatory theorem declarations have been checked with Lean 4.36.0.
The existing Python/Numba sampler is unchanged and is not formally verified.
See [formal HMC](docs/formal-hmc.md) and [proof status](docs/proof-status.md).

## Install

Python 3.12 or later (subject to the installed Numba release's supported
Python versions). From the repository directory:

```sh
python -m pip install -e .
```

For development:

```sh
python -m pip install -e ".[test]"
ruff format .
ruff check .
python -m pytest -q
```

The initial version has been tested with Python 3.13.5, NumPy 2.3.5 and Numba
0.65.1 on Linux x86-64. CI also targets Windows and macOS, with Python
3.12, 3.13 and 3.14. The initial GitHub Python and Lean workflows passed
on commit `946d47a`. Independent Lean checking and frozen-baseline
comparison are configured on Ubuntu 24.04; their new CI verdicts are pending.

## Quick start

```python
import numpy as np
from numba_samplers.backends import gaussian
from numba_samplers.samplers.hmc import sample

# A Gaussian specified by a mean and precision (inverse covariance).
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

print(fit.draws.shape)  # (4, 2000, 2)
print(fit.acceptance_rate)  # One value per chain
print(fit.divergent.sum())  # Diagnostic flags
```

Use `engine="reference"` and `parallel_chains=1` to execute the same
algorithm in readable Python. This version has no step-size or mass-matrix
adaptation: `warmup` only discards initial transitions. The default engine
compiles the density and the entire per-chain loop with Numba; it does not
silently fall back to object mode.

## Write your own model

```python
import numpy as np
from numba_samplers.samplers.hmc import sample


def density(q):
    return -0.5 * np.sum(q * q), -q


fit = sample(density, [0.0, 0.0], step_size=0.25, n_steps=(4, 12), seed=42)
```

A model provides a deterministic `(log_density, gradient)` for a contiguous
one-dimensional float64 parameter vector. For native execution, it must be
Numba nopython-compatible. The gradient must be the derivative of the same
log density, including any transformations/Jacobians. See the
[backend contract](docs/backends.md) for details.

## Repository layout

```
src/numba_samplers/
    backends/           Analytical targets and future optional integrations
    common/             Shared result types only, initially
    samplers/
        hmc/            Reference kernels, Numba specialization, public API
proofs/
    SamplerProofs/
        Common/         Measure kernels, mixtures and verification contract
        HMC/            Exact algorithm, measure proofs and Float reference
        Numerical/      Error bounds and binary64 certificates
    Audit.lean          Axiom audit
    required-theorems.txt  Mandatory declaration inventory
    Demo.lean           Executable Lean example
docs/                   Human-readable derivations and implementation guide
examples/               Minimal example scripts
tests/                  Sampler and backend tests, numerical/statistical checks
validation/             Small standalone calibration experiment
.github/workflows/      Python CI and independent Lean verification
```

Future algorithms should have their own subpackages (`nuts/`, `mala/`,
`rmhmc/`, etc.) when implemented. Do not add abstract interfaces or shared
kernels until multiple concrete implementations need them.

## Documentation

- [Lean-first HMC: formal algorithm, proofs and numerical certificates](docs/formal-hmc.md)
- [HMC: step-by-step mathematical specification and code mapping](docs/hmc.md)
- [Backend and autodiff design](docs/backends.md)
- [Verification and proof status](docs/proof-status.md)
- [Validation, calibration and weakness discovery](docs/validation.md)
- [Development roadmap and RMHMC research](docs/roadmap.md)
- [Lean setup, axiom audit and independent verification](proofs/README.md)

The mathematical documents are the human-facing specification. Lean
formalizes selected theorems with stable identifiers. Proof status is kept
separate from implementation tests; neither is a claim of end-to-end
floating-point correctness.
