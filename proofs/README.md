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


### Independent verification (Linux)

The GitHub workflow keeps the ordinary warning-free build, executable demo
and exact 90-name axiom audit. It also runs the following separate gates:

1. Install the distribution Bubblewrap package and verify a sandbox with a
   new `/proc`, private network and all namespaces used by Lake. If Ubuntu
   24.04 AppArmor blocks this, load the distribution's `bwrap-userns-restrict`
   profile. Do not change global namespace restrictions, run the checker as
   root or bypass the sandbox. `ci_sandbox.sh` is intended for a disposable
   GitHub-hosted runner, not arbitrary developer machines.
2. `lake check --paranoid` replays the default proof library using the Lean
   kernel and the five bundled checkers: leanchecker-paranoid, lean4lean,
   nanoda, con-leche and con-ron. Any failure fails CI.
3. `compare_baseline.py` builds its configuration from a separately built,
   trusted Git snapshot of the original project, commit
   `946d47a7e172b45e18ab15ebea2727f7d8cf8cca`. The CI workflow extracts and
   builds that commit in an independent directory with its pinned Mathlib
   dependencies. The script exports the baseline with the exact additional
   kernel roots required by Lake 4.36.0 and invokes
   `lake comparator --paranoid --challenge-from-export=... --config=...`.
   Lake builds and exports the **current solution** in its own sandbox, then
   compares the frozen theorem statements and their referenced definitions,
   checks axiom dependencies and invokes the bundled checkers. There are no
   definition holes. The baseline's 90 mandatory names cannot be removed
   from the current audit. New declarations are permitted and covered by
   the current library check and audit when added to its inventory.

The fixed Git reference makes this stronger than comparing the current
project against a challenge that imports its current definitions. It is a
strict regression contract, not a proof of all mathematical requirements,
not a formal proof of Python/Numba, and not a security guarantee against
someone who can also edit the workflow or trusted baseline. Legitimate
changes to frozen definitions, theorem types or dependencies require an
explicitly reviewed baseline change; keep the old contract where possible.

For local Linux verification with a working Bubblewrap installation, first
build the current proof project as above, then run `lake check --paranoid`.
For the comparison, use a separate checkout of the exact baseline commit
and build its `proofs/` directory using the same pinned toolchain and the
normal instructions above. From the current `proofs/` directory run:

```sh
python compare_baseline.py /absolute/path/to/baseline/proofs /absolute/path/to/comparator-output
```

The output directory contains the challenge export and JSON configuration;
CI uploads only the configuration and diagnostic logs, not the potentially
large export. Do not treat a prebuilt solution export as a verification of
current source. The offline container used for development cannot mount a
new `/proc` in Bubblewrap; its failed sandbox tests are not a successful
independent checker run. The new GitHub workflow must pass before claiming
independent verification of the sampler library.
