# Model backend and autodiff contract

## First implementation

The sampler depends on one mathematical operation, not on a specific model
language. A density callback takes a contiguous `(D,)` float64 vector and
returns `(float64 scalar, (D,) float64 gradient array)`. It is deterministic,
side-effect free, and does not mutate its inputs or expose a shared mutable
output buffer. A finite initial density and gradient are required. The
callback should return nonfinite values for invalid proposals; unexpected
programming errors should propagate rather than be hidden by the sampler.
It must use the same unconstrained target, including transformation
Jacobians, for its density and derivative. A callback returning a gradient
of another function is not a valid backend.

`backends/analytical.py` provides a Gaussian factory. It checks and snapshots
the mean and positive-definite precision. Its scalar log density omits the
constant normalization, and its gradient is exactly -precision @ (q-mean).
The explicit matrix-vector loop avoids making SciPy a runtime dependency of
Numba's compiled linear algebra. The use of a dense precision makes each
Gaussian evaluation O(D^2); this is a reference target, not a large-model
optimization.

The reference engine can use an ordinary Python function. The Numba engine
compiles that same callback with `njit`, or accepts an already compiled CPU
dispatcher. No Python callback is used inside the compiled sampling loop.
Numba is not, by itself, a general automatic differentiation system.

## Planned optional backends (not implemented)

| Backend | Initial route | Native loop considerations |
| --- | --- | --- |
| Analytical | User-written gradient | Fully compiled today |
| Finite differences | Reference validation | Not an exact gradient or default sampler backend |
| PyStan | Versioned C ABI | Direct native function pointer, per-chain data/model handle |
| BridgeStan | C ABI | Direct native function pointer, lifetime and error handling |
| JAX | `value_and_grad` | Python/JAX reference first; native bridge or different engine later |
| Other autodiff | Optional adapter | Only after proving input/output and device semantics |

Do not make these dependencies mandatory. There is no need to implement a
new general-purpose autodiff system to develop HMC or RMHMC: analytically
known derivatives provide the first test targets. A JAX function cannot
just be passed into `njit` and assumed to work without Python crossings.

## Higher derivatives for future algorithms

Add optional capabilities rather than changing the first-order HMC
contract prematurely. Future Numba-native entry points should return or fill
caller-owned float64 buffers with explicit status codes:

- log density and gradient;
- Hessian-vector product H(q)v;
- selected Hessian blocks or diagonal;
- full Hessian, when supported;
- metric derivatives or contracted third-order derivatives when required.

For PyStan, library/model pointers must remain live throughout sampling,
with independent chain handles and no shared scratch memory. The adapter
must include the correct ABI version, dimension and derivative capabilities.
No external sampler should guess undocumented pointer layouts. Numerical
HVPs are useful for testing but are not automatically compatible with
RMHMC's exact Hamiltonian force and volume-preservation argument.
