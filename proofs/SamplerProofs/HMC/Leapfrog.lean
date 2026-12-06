module

public import Mathlib.Algebra.Group.Basic

/-! # Exact-arithmetic leapfrog reversibility

This algebraic specification applies to real vector spaces, but needs only
an additive commutative group. The half-step force is `f(q)` and the full-step
velocity is `v(p)`. The velocity must be odd (true of a fixed mass matrix).
This file does not model rounding, invalid floating-point states or the
Jacobian of the proposal. See docs/hmc.md, HMC-001 and HMC-002.
-/

@[expose] public section

namespace SamplerProofs.HMC

variable {V : Type*} [AddCommGroup V]

abbrev Phase (V : Type*) := V × V

def flip (z : Phase V) : Phase V := (z.1, -z.2)

def kick (f : V → V) (z : Phase V) : Phase V := (z.1, z.2 + f z.1)

def drift (v : V → V) (z : Phase V) : Phase V := (z.1 + v z.2, z.2)

def step (f v : V → V) (z : Phase V) : Phase V :=
  kick f (drift v (kick f z))

theorem flip_flip (z : Phase V) : flip (flip z) = z := by
  rcases z with ⟨q, p⟩
  simp [flip]

theorem kick_flip_kick (f : V → V) (z : Phase V) :
    kick f (flip (kick f z)) = flip z := by
  rcases z with ⟨q, p⟩
  change (q, -(p + f q) + f q) = (q, -p)
  simp [add_assoc]

theorem drift_flip_drift (v : V → V) (odd : ∀ p, v (-p) = -v p)
    (z : Phase V) : drift v (flip (drift v z)) = flip z := by
  rcases z with ⟨q, p⟩
  change (q + v p + v (-p), -p) = (q, -p)
  rw [odd p]
  simp [add_assoc]

/-- One complete leapfrog step is reversible under momentum negation. -/
theorem step_flip_step (f v : V → V) (odd : ∀ p, v (-p) = -v p)
    (z : Phase V) : step f v (flip (step f v z)) = flip z := by
  unfold step
  rw [kick_flip_kick, drift_flip_drift v odd, kick_flip_kick]

/-- A fixed number of steps. No state-dependent termination rule. -/
def trajectory (f v : V → V) : Nat → Phase V → Phase V
  | 0, z => z
  | n + 1, z => step f v (trajectory f v n z)

theorem trajectory_commute (f v : V → V) (n : Nat) (z : Phase V) :
    trajectory f v n (step f v z) = step f v (trajectory f v n z) := by
  induction n with
  | zero => rfl
  | succ n ih =>
    change step f v (trajectory f v n (step f v z)) =
      step f v (step f v (trajectory f v n z))
    rw [ih]

/-- HMC-001: reversibility of a fixed-length trajectory. -/
theorem trajectory_reversible (f v : V → V) (odd : ∀ p, v (-p) = -v p)
    (n : Nat) (z : Phase V) :
    trajectory f v n (flip (trajectory f v n z)) = flip z := by
  induction n with
  | zero => rfl
  | succ n ih =>
    change step f v (trajectory f v n (flip (step f v (trajectory f v n z)))) = flip z
    calc
      _ = trajectory f v n (step f v (flip (step f v (trajectory f v n z)))) :=
        (trajectory_commute f v n _).symm
      _ = trajectory f v n (flip (trajectory f v n z)) := by
        rw [step_flip_step f v odd]
      _ = flip z := ih

/-- HMC-002: the fixed-length proposal with a final flip is involutive. -/
theorem proposal_involutive (f v : V → V) (odd : ∀ p, v (-p) = -v p)
    (n : Nat) (z : Phase V) :
    flip (trajectory f v n (flip (trajectory f v n z))) = z := by
  rw [trajectory_reversible f v odd, flip_flip]

end SamplerProofs.HMC
