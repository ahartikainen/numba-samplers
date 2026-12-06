module

public import SamplerProofs.HMC.Algorithm
public import Mathlib.Tactic.Linarith

/-! Conditional numerical error certificates. The rounding residuals below
are real-valued differences between computed and exact operations. They are
NOT axioms about Lean Float, Numba, or the host FPU. A concrete arithmetic
backend must establish these bounds separately. -/
@[expose] public noncomputable section

namespace SamplerProofs.Numerical

open HMC

variable {d : Nat}

/-- Coordinatewise absolute error bound, also valid for an empty vector. -/
def Close (e : ℝ) (x y : Vec d) : Prop := ∀ i, |x i - y i| ≤ e

def LipschitzBound (F : Vec d → Vec d) (L : ℝ) : Prop :=
  ∀ x y e, 0 ≤ e → Close e x y → Close (L * e) (F x) (F y)

theorem close_self (x : Vec d) : Close 0 x x := by
  intro i
  simp

theorem close_mono {a b : ℝ} {x y : Vec d} (h : Close a x y) (hab : a ≤ b) : Close b x y :=
  fun i => le_trans (h i) hab

/-- Add two approximate quantities and one bounded local residual. -/
theorem close_add_residual {a b r : ℝ} {x x' y y' e : Vec d}
    (hx : Close a x' x) (hy : Close b y' y) (he : ∀ i, |e i| ≤ r) :
    Close (a + b + r) (x' + y' + e) (x + y) := by
  intro i
  change |x' i + y' i + e i - (x i + y i)| ≤ a + b + r
  rw [show x' i + y' i + e i - (x i + y i) = (x' i - x i) + (y' i - y i) + e i by ring]
  calc
    _ ≤ |(x' i - x i) + (y' i - y i)| + |e i| := abs_add_le _ _
    _ ≤ |x' i - x i| + |y' i - y i| + |e i| := by
      exact add_le_add_left (abs_add_le (x' i - x i) (y' i - y i)) |e i|
    _ ≤ _ := by linarith [hx i, hy i, he i]

/-- Scalar component multiplication, including scaling the gradient. -/
theorem scale_close {a L : ℝ} {x y : Vec d} (k : Vec d) (_ha : 0 ≤ a)
    (hk : ∀ i, |k i| ≤ L) (h : Close a x y) :
    Close (L * a) (fun i => k i * x i) (fun i => k i * y i) := by
  intro i
  change |k i * x i - k i * y i| ≤ L * a
  rw [← mul_sub, abs_mul]
  exact mul_le_mul (hk i) (h i) (abs_nonneg _) (le_trans (abs_nonneg _) (hk i))

theorem velocity_lipschitz (c : Config d) (L : ℝ)
    (h : ∀ i, |c.epsilon * c.invMass i| ≤ L) : LipschitzBound (velocity c) L := by
  intro x y e he hxy
  exact scale_close (fun i => c.epsilon * c.invMass i) he h hxy

theorem halfForce_lipschitz (c : Config d) (g : Vec d → Vec d) (L : ℝ)
    (hL : 0 ≤ L) (hg : LipschitzBound g L) :
    LipschitzBound (halfForce c g) (|c.epsilon / 2| * L) := by
  intro x y e he hxy
  have h := scale_close (fun _ : Fin d => c.epsilon / 2) (mul_nonneg hL he)
    (fun _ => le_rfl) (hg x y e he hxy)
  change Close ((|c.epsilon / 2| * L) * e)
    (fun i => (c.epsilon / 2) * g x i) (fun i => (c.epsilon / 2) * g y i)
  rw [mul_assoc]
  exact h

/-- A real-valued description of the computed kick/drift/kick with one
residual vector at each substep. Residuals include evaluation error. -/
def perturbedStep (f v : Vec d → Vec d) (r₁ r₂ r₃ : Vec d)
    (z : Phase (Vec d)) : Phase (Vec d) :=
  let p := z.2 + f z.1 + r₁
  let q := z.1 + v p + r₂
  (q, p + f q + r₃)

/-- Componentwise propagation, tighter than a single worst-case scalar. -/
def halfBudget (L eQ eP δ₁ : ℝ) : ℝ := eP + L * eQ + δ₁
def positionBudget (V eQ b δ₂ : ℝ) : ℝ := eQ + V * b + δ₂
def momentumBudget (L b c δ₃ : ℝ) : ℝ := b + L * c + δ₃

/-- This theorem follows the actual three updates in the reference algorithm. -/
theorem perturbed_step_bound (f v : Vec d → Vec d) (L V eQ eP δ₁ δ₂ δ₃ : ℝ)
    (hL : 0 ≤ L) (hV : 0 ≤ V) (heQ : 0 ≤ eQ) (heP : 0 ≤ eP)
    (hδ₁ : 0 ≤ δ₁) (hδ₂ : 0 ≤ δ₂)
    (hf : LipschitzBound f L) (hv : LipschitzBound v V)
    (z z' : Phase (Vec d)) (hq : Close eQ z'.1 z.1) (hp : Close eP z'.2 z.2)
    (r₁ r₂ r₃ : Vec d) (hr₁ : ∀ i, |r₁ i| ≤ δ₁)
    (hr₂ : ∀ i, |r₂ i| ≤ δ₂) (hr₃ : ∀ i, |r₃ i| ≤ δ₃) :
    let b := halfBudget L eQ eP δ₁
    let c := positionBudget V eQ b δ₂
    Close c (perturbedStep f v r₁ r₂ r₃ z').1 (step f v z).1 ∧
      Close (momentumBudget L b c δ₃) (perturbedStep f v r₁ r₂ r₃ z').2 (step f v z).2 := by
  let b := halfBudget L eQ eP δ₁
  let c := positionBudget V eQ b δ₂
  have hb : 0 ≤ b := add_nonneg (add_nonneg heP (mul_nonneg hL heQ)) hδ₁
  have hc : 0 ≤ c := add_nonneg (add_nonneg heQ (mul_nonneg hV hb)) hδ₂
  let p := z.2 + f z.1
  let p' := z'.2 + f z'.1 + r₁
  have hhalf : Close b p' p := close_add_residual hp (hf _ _ _ heQ hq) hr₁
  let q := z.1 + v p
  let q' := z'.1 + v p' + r₂
  have hpos : Close c q' q := close_add_residual hq (hv _ _ _ hb hhalf) hr₂
  have hmom : Close (momentumBudget L b c δ₃) (p' + f q' + r₃) (p + f q) :=
    close_add_residual hhalf (hf _ _ _ hc hpos) hr₃
  exact ⟨hpos, hmom⟩

/-- Error propagation across a fixed trajectory with uniform local bounds. -/
def budget (A δ : ℝ) : Nat → ℝ
  | 0 => 0
  | n + 1 => A * budget A δ n + δ

theorem budget_nonneg (A δ : ℝ) (hA : 0 ≤ A) (hδ : 0 ≤ δ) (n : Nat) : 0 ≤ budget A δ n := by
  induction n with
  | zero => simp [budget]
  | succ n ih => exact add_nonneg (mul_nonneg hA ih) hδ

theorem recurrence_bound (A δ : ℝ) (hA : 0 ≤ A) (e : Nat → ℝ)
    (h0 : e 0 ≤ 0) (hstep : ∀ n, e (n + 1) ≤ A * e n + δ) (n : Nat) : e n ≤ budget A δ n := by
  induction n with
  | zero => exact h0
  | succ n ih => exact (hstep n).trans (add_le_add_left (mul_le_mul_of_nonneg_left ih hA) δ)

theorem budget_closed_identity (A δ : ℝ) (n : Nat) :
    (A - 1) * budget A δ n = δ * (A ^ n - 1) := by
  induction n with
  | zero => simp [budget]
  | succ n ih =>
    rw [budget, pow_succ]
    calc
      _ = A * ((A - 1) * budget A δ n) + (A - 1) * δ := by ring
      _ = _ := by rw [ih]; ring

theorem budget_one (δ : ℝ) (n : Nat) : budget 1 δ n = n * δ := by
  induction n with
  | zero => simp [budget]
  | succ n ih => rw [budget, one_mul, ih, Nat.cast_succ]; ring

/-- A common coordinate error budget for a complete trajectory. -/
def amplification (L V : ℝ) : ℝ :=
  max (1 + V * (1 + L)) (1 + L + L * (1 + V * (1 + L)))

def localResidual (L V δ₁ δ₂ δ₃ : ℝ) : ℝ :=
  max (V * δ₁ + δ₂) (δ₁ + L * (V * δ₁ + δ₂) + δ₃)

def perturbedTrajectory (f v : Vec d → Vec d) (r₁ r₂ r₃ : Nat → Vec d) :
    Nat → Phase (Vec d) → Phase (Vec d)
  | 0, z => z
  | n+1, z => perturbedStep f v (r₁ n) (r₂ n) (r₃ n)
      (perturbedTrajectory f v r₁ r₂ r₃ n z)

/-- Derived rather than guessed amplification and local roundoff budgets.
Every step must meet the specified residual bounds. -/
theorem trajectory_error_bound (f v : Vec d → Vec d) (L V δ₁ δ₂ δ₃ : ℝ)
    (hL : 0 ≤ L) (hV : 0 ≤ V) (h₁ : 0 ≤ δ₁) (h₂ : 0 ≤ δ₂) (_h₃ : 0 ≤ δ₃)
    (hf : LipschitzBound f L) (hv : LipschitzBound v V)
    (r₁ r₂ r₃ : Nat → Vec d) (hr₁ : ∀ n i, |r₁ n i| ≤ δ₁)
    (hr₂ : ∀ n i, |r₂ n i| ≤ δ₂) (hr₃ : ∀ n i, |r₃ n i| ≤ δ₃)
    (z : Phase (Vec d)) (n : Nat) :
    let e := budget (amplification L V) (localResidual L V δ₁ δ₂ δ₃) n
    Close e (perturbedTrajectory f v r₁ r₂ r₃ n z).1 (trajectory f v n z).1 ∧
      Close e (perturbedTrajectory f v r₁ r₂ r₃ n z).2 (trajectory f v n z).2 := by
  have hA : 0 ≤ amplification L V :=
    (add_nonneg (by norm_num) (mul_nonneg hV (add_nonneg (by norm_num) hL))).trans (le_max_left _ _)
  have hδ : 0 ≤ localResidual L V δ₁ δ₂ δ₃ :=
    (add_nonneg (mul_nonneg hV h₁) h₂).trans (le_max_left _ _)
  induction n with
  | zero => exact ⟨close_self _, close_self _⟩
  | succ n ih =>
    let e := budget (amplification L V) (localResidual L V δ₁ δ₂ δ₃) n
    have he : 0 ≤ e := budget_nonneg _ _ hA hδ n
    have h := perturbed_step_bound f v L V e e δ₁ δ₂ δ₃ hL hV he he h₁ h₂ hf hv
      (trajectory f v n z) (perturbedTrajectory f v r₁ r₂ r₃ n z) ih.1 ih.2
      (r₁ n) (r₂ n) (r₃ n) (hr₁ n) (hr₂ n) (hr₃ n)
    have hq : positionBudget V e (halfBudget L e e δ₁) δ₂ ≤
        amplification L V * e + localResidual L V δ₁ δ₂ δ₃ := by
      calc
        _ = (1 + V * (1 + L)) * e + (V * δ₁ + δ₂) := by
          unfold positionBudget halfBudget; ring
        _ ≤ _ := add_le_add (mul_le_mul_of_nonneg_right (le_max_left _ _) he) (le_max_left _ _)
    have hp : momentumBudget L (halfBudget L e e δ₁) (positionBudget V e (halfBudget L e e δ₁) δ₂) δ₃ ≤
        amplification L V * e + localResidual L V δ₁ δ₂ δ₃ := by
      calc
        _ = (1 + L + L * (1 + V * (1 + L))) * e + (δ₁ + L * (V * δ₁ + δ₂) + δ₃) := by
          unfold momentumBudget positionBudget halfBudget; ring
        _ ≤ _ := add_le_add (mul_le_mul_of_nonneg_right (le_max_right _ _) he) (le_max_right _ _)
    exact ⟨close_mono h.1 hq, close_mono h.2 hp⟩

/-- Bound error in a multiply followed by an add, with two independently
bounded roundoffs. This is not a proof of any specific FPU's rounding. -/
theorem multiply_add_roundoff (x y z m out u : ℝ) (_hu : 0 ≤ u)
    (hm : |m - x * y| ≤ u * |x * y|)
    (ho : |out - (m + z)| ≤ u * |m + z|) :
    |out - (x * y + z)| ≤ u * |x * y| + u * |m + z| := by
  rw [show out - (x * y + z) = (out - (m + z)) + (m - x * y) by ring]
  exact (abs_add_le _ _).trans (by linarith)

end SamplerProofs.Numerical
