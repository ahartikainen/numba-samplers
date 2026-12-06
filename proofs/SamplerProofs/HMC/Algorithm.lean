module

public import SamplerProofs.HMC.Volume
public import SamplerProofs.Common.Position
public import Mathlib.Analysis.SpecialFunctions.Exp
public import Mathlib.Tactic.Ring

/-! Concrete diagonal-mass Euclidean HMC in exact arithmetic. The transition
samples independent momentum from the normalized quadratic density, uses a
fixed number of leapfrog steps, applies the Metropolis test, and discards
momentum. The normalizing constants are explicit; their integral conditions
are part of the target contract. -/
@[expose] public noncomputable section

open MeasureTheory
open scoped ENNReal BigOperators

namespace SamplerProofs.HMC

abbrev Vec (d : Nat) := Fin d → ℝ

/-- Diagonal inverse momentum covariance and fixed integrator settings. -/
structure Config (d : Nat) where
  invMass : Vec d
  invMass_pos : ∀ i, 0 < invMass i
  epsilon : ℝ
  epsilon_pos : 0 < epsilon
  steps : Nat
  steps_pos : 0 < steps

variable {d : Nat}

def halfForce (c : Config d) (g : Vec d → Vec d) (q : Vec d) : Vec d :=
  fun i => (c.epsilon / 2) * g q i

def velocity (c : Config d) (p : Vec d) : Vec d :=
  fun i => c.epsilon * c.invMass i * p i

theorem velocity_odd (c : Config d) (p : Vec d) : velocity c (-p) = -velocity c p := by
  funext i
  simp [velocity]

theorem halfForce_measurable (c : Config d) (g : Vec d → Vec d) (hg : Measurable g) :
    Measurable (halfForce c g) :=
  Measurable.of_eval (fun i => measurable_const.mul ((measurable_pi_apply i).comp hg))

theorem velocity_measurable (c : Config d) : Measurable (velocity c) :=
  Measurable.of_eval (fun i => measurable_const.mul (measurable_pi_apply i))

/-- The diagonal quadratic kinetic energy. -/
def kinetic (c : Config d) (p : Vec d) : ℝ :=
  (1 / 2) * ∑ i, p i * c.invMass i * p i

theorem kinetic_nonneg (c : Config d) (p : Vec d) : 0 ≤ kinetic c p := by
  unfold kinetic
  apply mul_nonneg (by norm_num)
  apply Finset.sum_nonneg
  intro i _
  rw [show p i * c.invMass i * p i = c.invMass i * (p i)^2 by ring]
  exact mul_nonneg (le_of_lt (c.invMass_pos i)) (sq_nonneg _)

theorem kinetic_even (c : Config d) (p : Vec d) : kinetic c (-p) = kinetic c p := by
  unfold kinetic
  simp

theorem kinetic_measurable (c : Config d) : Measurable (kinetic c) := by
  apply measurable_const.mul
  exact Finset.measurable_sum _ (fun i _ => ((measurable_pi_apply i).mul measurable_const).mul
    (measurable_pi_apply i))

def energy (c : Config d) (ell : Vec d → ℝ) (z : Phase (Vec d)) : ℝ :=
  -ell z.1 + kinetic c z.2

/-- Our concrete deterministic proposal, including the final momentum flip. -/
def proposal (c : Config d) (g : Vec d → Vec d) (z : Phase (Vec d)) : Phase (Vec d) :=
  flip (trajectory (halfForce c g) (velocity c) c.steps z)

theorem concrete_proposal_involutive (c : Config d) (g : Vec d → Vec d) :
    Function.Involutive (proposal c g) :=
  proposal_involutive (halfForce c g) (velocity c) (velocity_odd c) c.steps

/-- Positive finite density, multiplied by an explicit normalizing constant. -/
def scaledExp {X : Type*} (k : ℝ) (f : X → ℝ) (x : X) : ℝ≥0∞ :=
  ENNReal.ofReal (k * Real.exp (f x))

theorem scaledExp_measurable {X : Type*} [MeasurableSpace X] (k : ℝ) (f : X → ℝ)
    (hf : Measurable f) : Measurable (scaledExp k f) :=
  (measurable_const.mul (Real.continuous_exp.measurable.comp hf)).ennreal_ofReal

theorem scaledExp_pos {X : Type*} (k : ℝ) (hk : 0 < k) (f : X → ℝ) (x : X) :
    0 < scaledExp k f x := ENNReal.ofReal_pos.mpr (mul_pos hk (Real.exp_pos _))

def jointDensity (c : Config d) (ell : Vec d → ℝ) (cq cp : ℝ)
    (z : Phase (Vec d)) : ℝ≥0∞ :=
  scaledExp cq ell z.1 * scaledExp cp (fun p => -kinetic c p) z.2

theorem jointDensity_eq_energy (c : Config d) (ell : Vec d → ℝ) (cq cp : ℝ)
    (hq : 0 < cq) (z : Phase (Vec d)) :
    jointDensity c ell cq cp z = scaledExp (cq * cp) (fun z => -energy c ell z) z := by
  unfold jointDensity scaledExp energy
  rw [← ENNReal.ofReal_mul (le_of_lt (mul_pos hq (Real.exp_pos _)))]
  congr 1
  change cq * Real.exp (ell z.1) * (cp * Real.exp (-kinetic c z.2)) =
    cq * cp * Real.exp (-(-ell z.1 + kinetic c z.2))
  rw [show -(-ell z.1 + kinetic c z.2) = ell z.1 + -kinetic c z.2 by ring, Real.exp_add]
  ring

/-- The density-ratio rule is exactly the energy-difference rule. -/
theorem acceptance_energy (c : Config d) (ell : Vec d → ℝ) (cq cp : ℝ)
    (hq : 0 < cq) (hp : 0 < cp) (T : Phase (Vec d) → Phase (Vec d)) (z : Phase (Vec d)) :
    Common.accept (jointDensity c ell cq cp) T z =
      ENNReal.ofReal (min 1 (Real.exp (energy c ell z - energy c ell (T z)))) := by
  unfold Common.accept
  rw [jointDensity_eq_energy c ell cq cp hq, jointDensity_eq_energy c ell cq cp hq]
  unfold scaledExp
  rw [← ENNReal.ofReal_div_of_pos (mul_pos (mul_pos hq hp) (Real.exp_pos _)),
    mul_div_mul_left _ _ (ne_of_gt (mul_pos hq hp)), ← Real.exp_sub,
    show -energy c ell (T z) - -energy c ell z = energy c ell z - energy c ell (T z) by ring,
    ENNReal.ofReal_min, ENNReal.ofReal_one]

variable (m : Measure (Vec d)) [SFinite m] [m.IsAddLeftInvariant] [m.IsNegInvariant]

/-- Actual ideal transition with independent momentum refreshment. -/
def hmc (c : Config d) (ell : Vec d → ℝ) (g : Vec d → Vec d) (cq cp : ℝ) (q : Vec d) :
    Measure (Vec d) :=
  Common.positionMove (m.withDensity (scaledExp cp (fun p => -kinetic c p)))
    (Common.mh (jointDensity c ell cq cp) (proposal c g)) q

theorem concrete_proposal_preserves (c : Config d) (g : Vec d → Vec d) (hg : Measurable g) :
    MeasurePreserving (proposal c g) (m.prod m) (m.prod m) :=
  proposal_preserves m (halfForce c g) (velocity c) (halfForce_measurable c g hg)
    (velocity_measurable c) c.steps

theorem jointDensity_measurable (c : Config d) (ell : Vec d → ℝ) (hell : Measurable ell)
    (cq cp : ℝ) : Measurable (jointDensity c ell cq cp) :=
  ((scaledExp_measurable cq ell hell).comp measurable_fst).mul
    ((scaledExp_measurable cp _ (kinetic_measurable c).neg).comp measurable_snd)

theorem hmc_measurable (c : Config d) (ell : Vec d → ℝ) (hell : Measurable ell)
    (g : Vec d → Vec d) (hg : Measurable g) (cq cp : ℝ) : Measurable (hmc m c ell g cq cp) := by
  apply Common.positionMove_measurable
  exact Common.mh_measurable _ _ (jointDensity_measurable c ell hell cq cp)
    (concrete_proposal_preserves m c g hg).measurable

theorem hmc_probability (c : Config d) (ell : Vec d → ℝ) (hell : Measurable ell)
    (g : Vec d → Vec d) (hg : Measurable g) (cq cp : ℝ)
    (hMomentum : IsProbabilityMeasure (m.withDensity (scaledExp cp (fun p => -kinetic c p))))
    (q : Vec d) : IsProbabilityMeasure (hmc m c ell g cq cp q) := by
  let := hMomentum
  apply Common.positionMove_probability
  · exact Common.mh_measurable _ _ (jointDensity_measurable c ell hell cq cp)
      (concrete_proposal_preserves m c g hg).measurable
  · exact Common.mh_probability _ _

/-- Principal correctness theorem for our specified diagonal-mass HMC move.
The base measure is sigma-finite (or s-finite), translation and negation
invariant. On R^d this is Lebesgue measure. The momentum law is required
to be normalized; the target density need not be normalized for invariance.
The force can be any deterministic measurable position function: a true
gradient improves efficiency but is not needed for this MH invariance proof. -/
theorem hmc_invariant (c : Config d) (ell : Vec d → ℝ) (hell : Measurable ell)
    (g : Vec d → Vec d) (hg : Measurable g) (cq cp : ℝ) (hq : 0 < cq) (hp : 0 < cp)
    (hMomentum : IsProbabilityMeasure (m.withDensity (scaledExp cp (fun p => -kinetic c p)))) :
    (m.withDensity (scaledExp cq ell)).bind (hmc m c ell g cq cp) =
      m.withDensity (scaledExp cq ell) := by
  let := hMomentum
  apply Common.positionMove_invariant
  · exact Common.mh_measurable _ _ (jointDensity_measurable c ell hell cq cp)
      (concrete_proposal_preserves m c g hg).measurable
  · have hm : Measurable (fun p : Vec d => -kinetic c p) := (kinetic_measurable c).neg
    rw [prod_withDensity (μ := m) (ν := m) (scaledExp_measurable cq ell hell)
      (scaledExp_measurable cp _ hm)]
    apply Common.mh_invariant _ _ _ (jointDensity_measurable c ell hell cq cp)
    · intro z
      rw [jointDensity_eq_energy c ell cq cp hq]
      exact ne_of_gt (scaledExp_pos _ (mul_pos hq hp) _ z)
    · intro z
      rw [jointDensity_eq_energy c ell cq cp hq]
      exact ENNReal.ofReal_ne_top
    · exact concrete_proposal_preserves m c g hg
    · exact concrete_proposal_involutive c g

end SamplerProofs.HMC
