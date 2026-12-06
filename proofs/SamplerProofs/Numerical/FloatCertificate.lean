module

public import SamplerProofs.Numerical.Bounds
public import SamplerProofs.HMC.Executable

/-! Concrete binary64 certificates using Lean 4.36's logical Float model.
Decode finite values to exact dyadic rationals and check a requested error
bound without using host floating-point arithmetic for the check. These
lemmas certify individual results, not an unconditional rounding theorem
for every operation or a compiled C/Numba backend. -/
@[expose] public section

namespace SamplerProofs.Numerical

/-- Exact rational interpretation of finite IEEE binary64 bit patterns.
Both signed zeros denote zero. NaN and infinity have no real value. -/
def dyadic (x : Float) : Option ℚ :=
  match x.toModel.unpack with
  | .zero _ => some 0
  | .finite s m e _ =>
    let a : ℚ := (m : ℚ) * (2 : ℚ) ^ e
    some (if s = .negative then -a else a)
  | _ => none

/-- The arithmetic that checks the certificate is rational, not Float. -/
def checkBinary (op : Float → Float → Float) (exactOp : ℚ → ℚ → ℚ)
    (x y : Float) (bound : ℚ) : Bool :=
  match dyadic x, dyadic y, dyadic (op x y) with
  | some a, some b, some c => decide (|c - exactOp a b| ≤ bound)
  | _, _, _ => false

theorem binary_certificate_sound (op : Float → Float → Float) (exactOp : ℚ → ℚ → ℚ)
    (x y : Float) (bound a b c : ℚ) (hx : dyadic x = some a) (hy : dyadic y = some b)
    (hc : dyadic (op x y) = some c) (h : checkBinary op exactOp x y bound = true) :
    |c - exactOp a b| ≤ bound := by
  simpa [checkBinary, hx, hy, hc] using h

/-- Finite addition, with an error bound on the real interpretation. -/
theorem add_certificate_real (x y : Float) (bound a b c : ℚ)
    (hx : dyadic x = some a) (hy : dyadic y = some b) (hc : dyadic (x+y) = some c)
    (h : checkBinary (· + ·) (· + ·) x y bound = true) :
    |(c : ℝ) - ((a : ℝ) + (b : ℝ))| ≤ (bound : ℝ) := by
  have hq := binary_certificate_sound (· + ·) (· + ·) x y bound a b c hx hy hc h
  exact_mod_cast hq

/-- Finite multiplication, with an error bound on the real interpretation. -/
theorem mul_certificate_real (x y : Float) (bound a b c : ℚ)
    (hx : dyadic x = some a) (hy : dyadic y = some b) (hc : dyadic (x*y) = some c)
    (h : checkBinary (· * ·) (· * ·) x y bound = true) :
    |(c : ℝ) - ((a : ℝ) * (b : ℝ))| ≤ (bound : ℝ) := by
  have hq := binary_certificate_sound (· * ·) (· * ·) x y bound a b c hx hy hc h
  exact_mod_cast hq

/-- One plus 2^53 rounds to 2^53. The loss of information is proven by
kernel reduction of the logical Float model, not native execution. -/
theorem binary64_noninjective_add :
    (Float.ofBits 0x3ff0000000000000 + Float.ofBits 0x4340000000000000).toBits =
      (Float.ofBits 0x0000000000000000 + Float.ofBits 0x4340000000000000).toBits := by
  decide +kernel

theorem binary64_rounding_example :
    checkBinary (· + ·) (· + ·) (Float.ofBits 0x3ff0000000000000)
      (Float.ofBits 0x4340000000000000) 1 = true := by
  decide +kernel

theorem binary64_rounding_detected :
    checkBinary (· + ·) (· + ·) (Float.ofBits 0x3ff0000000000000)
      (Float.ofBits 0x4340000000000000) 0 = false := by
  decide +kernel

theorem binary64_nonfinite_rejected :
    checkBinary (· * ·) (· * ·) (Float.ofBits 0x7fefffffffffffff)
      (Float.ofBits 0x4000000000000000) 1 = false := by
  decide +kernel

/-- Compare one finite binary64 value against an exact rational reference. -/
def checkValue (x : Float) (reference bound : ℚ) : Bool :=
  match dyadic x with
  | some a => decide (|a - reference| ≤ bound)
  | none => false

theorem value_certificate_real (x : Float) (reference bound a : ℚ)
    (hx : dyadic x = some a) (h : checkValue x reference bound = true) :
    |(a : ℝ) - (reference : ℝ)| ≤ (bound : ℝ) := by
  have hq : |a - reference| ≤ bound := by simpa [checkValue, hx] using h
  exact_mod_cast hq

open HMC

variable {d : Nat}

def checkVector (x : FVec d) (reference : Coordinates d ℚ) (bound : ℚ) : Bool :=
  (List.finRange d).all (fun i => checkValue (x i) (reference i) bound)

theorem vector_certificate_real (x : FVec d) (reference : Coordinates d ℚ) (bound : ℚ)
    (actual : Coordinates d ℚ) (hx : ∀ i, dyadic (x i) = some (actual i))
    (h : checkVector x reference bound = true) :
    Close (bound : ℝ) (fun i => (actual i : ℝ)) (fun i => (reference i : ℝ)) := by
  intro i
  have hval := List.all_eq_true.mp h i (List.mem_finRange i)
  exact value_certificate_real _ _ _ _ (hx i) hval

/-- Exact rational reference, independent of host FPU. -/
def rationalTrajectory (half eps : ℚ) (invMass : Coordinates d ℚ)
    (g : Coordinates d ℚ → Coordinates d ℚ) :
    Nat → Coordinates d ℚ × Coordinates d ℚ → Coordinates d ℚ × Coordinates d ℚ
  | 0, z => z
  | n+1, z => rationalTrajectory half eps invMass g n (stepCore half eps invMass g z)

noncomputable def castVec (x : Coordinates d ℚ) : Vec d := fun i => x i

noncomputable def castPhase (z : Coordinates d ℚ × Coordinates d ℚ) : Phase (Vec d) :=
  (castVec z.1, castVec z.2)

/-- Exact rational arithmetic agrees with the real specification if the
rational gradient agrees with the real gradient on rational positions. -/
theorem rational_step_cast (half eps : ℚ) (mass : Coordinates d ℚ)
    (g : Coordinates d ℚ → Coordinates d ℚ) (gr : Vec d → Vec d)
    (hg : ∀ q, castVec (g q) = gr (castVec q))
    (z : Coordinates d ℚ × Coordinates d ℚ) :
    castPhase (stepCore half eps mass g z) =
      stepCore (half : ℝ) (eps : ℝ) (castVec mass) gr (castPhase z) := by
  have hk (x y : Coordinates d ℚ) : castVec (kickCore half x y) =
      kickCore (half : ℝ) (castVec x) (castVec y) := by
    funext i; simp [castVec, kickCore]
  have hd (q p : Coordinates d ℚ) : castVec (driftCore eps mass q p) =
      driftCore (eps : ℝ) (castVec mass) (castVec q) (castVec p) := by
    funext i; simp [castVec, driftCore]
  unfold stepCore castPhase
  simp only [hk, hg, hd]

/-- Connect the exact rational trajectory used by certificates to the
same real leapfrog trajectory that the posterior-invariance proof uses. -/
theorem rational_trajectory_cast (half eps : ℚ) (mass : Coordinates d ℚ)
    (g : Coordinates d ℚ → Coordinates d ℚ) (gr : Vec d → Vec d)
    (hg : ∀ q, castVec (g q) = gr (castVec q)) (c : Config d)
    (hh : (half : ℝ) = c.epsilon / 2) (he : (eps : ℝ) = c.epsilon)
    (hm : castVec mass = c.invMass) (n : Nat)
    (z : Coordinates d ℚ × Coordinates d ℚ) :
    castPhase (rationalTrajectory half eps mass g n z) =
      trajectory (halfForce c gr) (velocity c) n (castPhase z) := by
  induction n generalizing z with
  | zero => rfl
  | succ n ih =>
    change castPhase (rationalTrajectory half eps mass g n (stepCore half eps mass g z)) = _
    rw [ih, rational_step_cast half eps mass g gr hg, hh, he, hm, real_stepCore_eq c gr,
      trajectory_commute]
    rfl

/-- Check both position and momentum against a supplied exact rational
trajectory. False includes nonfinite values. This is a posteriori, not a
universal floating-point guarantee. -/
def checkPhase (actual : FloatPhase d) (reference : Coordinates d ℚ × Coordinates d ℚ)
    (bound : ℚ) : Bool := checkVector actual.1 reference.1 bound && checkVector actual.2 reference.2 bound

theorem phase_certificate_real (actual : FloatPhase d) (reference decoded : Coordinates d ℚ × Coordinates d ℚ)
    (bound : ℚ) (hq : ∀ i, dyadic (actual.1 i) = some (decoded.1 i))
    (hp : ∀ i, dyadic (actual.2 i) = some (decoded.2 i)) (h : checkPhase actual reference bound = true) :
    Close (bound : ℝ) (fun i => (decoded.1 i : ℝ)) (fun i => (reference.1 i : ℝ)) ∧
      Close (bound : ℝ) (fun i => (decoded.2 i : ℝ)) (fun i => (reference.2 i : ℝ)) := by
  have hpair : checkVector actual.1 reference.1 bound = true ∧
      checkVector actual.2 reference.2 bound = true := by simpa [checkPhase] using h
  exact ⟨vector_certificate_real _ _ _ _ hq hpair.1, vector_certificate_real _ _ _ _ hp hpair.2⟩

end SamplerProofs.Numerical
