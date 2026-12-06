# Lean proof project

This is independent of the Python package. It pins Lean and Mathlib to
v4.36.0. Install elan on an internet-connected Linux/macOS system or use
GitHub Actions. With elan on PATH:

```sh
cd proofs
lean --version
lake exe cache get Mathlib.Algebra.Group.Basic Mathlib.Algebra.Order.GroupWithZero.Basic \
  Mathlib.MeasureTheory.Group.Prod Mathlib.MeasureTheory.Measure.WithDensity \
  Mathlib.MeasureTheory.Measure.GiryMonad Mathlib.Analysis.SpecialFunctions.Exp \
  Mathlib.Tactic.Ring Mathlib.Tactic.Linarith
lake --wfail build
lake env lean Audit.lean > axiom-report.txt
python check_axioms.py axiom-report.txt
lake env lean --run Demo.lean
```

The committed `lake-manifest.json` records exact Git revisions for Mathlib
and all transitive package dependencies. Do not run `lake update` in normal
CI: that is an explicit dependency-upgrade operation. `lake exe cache get`
with specific modules downloads their dependency closures.

### Offline Linux development

Use the matching Linux x86-64 Lean release plus Mathlib and the pinned
dependency source checkouts. For example, after extracting the offline
bundle into a directory containing `lean-4.36.0-linux/` and `mathlib4/`:

```sh
# Run from the repository's proofs/ directory.
export OFFLINE_ROOT=/absolute/path/to/lean-offline
export PATH="$OFFLINE_ROOT/lean-4.36.0-linux/bin:$PATH"
mkdir -p .lake/packages
ln -s "$OFFLINE_ROOT/mathlib4" .lake/packages/mathlib
for dep in "$OFFLINE_ROOT/mathlib4/.lake/packages/"*; do
    ln -s "$dep" ".lake/packages/$(basename "$dep")"
done
lean --version
lake --no-cache --wfail build
lake --no-cache env lean Audit.lean > axiom-report.txt
python check_axioms.py axiom-report.txt
lake env lean --run Demo.lean
```

These link commands assume `.lake/packages` does not already contain the
named entries. Verify the bundle's checksums and dependency commit hashes
against the manifest before using it. The source directories must be
writable for the first offline compilation. If archive ownership differs
from the local user, arrange appropriate permissions and Git trust for
those specific checkouts. No precompiled Mathlib cache is required, but
building its initial dependency closure can take several minutes.

The proof project was verified locally using the same offline dependency
layout and Lean 4.36.0. See the [recorded status](../docs/proof-status.md).

The current library formalizes the concrete exact HMC transition and its
conditional normalized Markov contract. All 90 mandatory theorem
declarations passed the Lean build and axiom audit; the allowed axioms are
`propext`, `Classical.choice`, `Quot.sound`. The audit rejects empty,
missing, duplicate or unexpected entries against `required-theorems.txt`.
The inventory is not a proof that no mathematical obligations are missing;
review changes to theorem statements and assumptions independently.

The executable demo accepts explicit momentum and log-uniform inputs. It
is not a PRNG or a proof of the host's compiler/runtime. See
[`docs/formal-hmc.md`](../docs/formal-hmc.md) and
[`docs/proof-status.md`](../docs/proof-status.md).
