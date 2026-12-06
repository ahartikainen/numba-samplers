module

public import SamplerProofs.HMC.Algorithm
public import SamplerProofs.Common.Mixture

/-! Choose a trajectory length independently of the current position. The
positive integer length is encoded by Nat.succ, avoiding a zero-length step.
No adaptation or state-dependent choice is part of this theorem. -/
@[expose] public noncomputable section

open MeasureTheory
open scoped ENNReal

namespace SamplerProofs.HMC

variable {d : Nat}
variable (m : Measure (Vec d)) [SFinite m] [m.IsAddLeftInvariant] [m.IsNegInvariant]

def withLength (c : Config d) (n : Nat) : Config d :=
  { c with steps := n + 1, steps_pos := Nat.zero_lt_succ n }

/-- The probability mass w n selects a trajectory of length n+1. -/
def randomizedHMC (c : Config d) (ell : Vec d → ℝ) (g : Vec d → Vec d)
    (cq cp : ℝ) (w : Nat → ℝ≥0∞) : Vec d → Measure (Vec d) :=
  Common.mix w (fun n => hmc m (withLength c n) ell g cq cp)

theorem randomizedHMC_measurable (c : Config d) (ell : Vec d → ℝ) (hell : Measurable ell)
    (g : Vec d → Vec d) (hg : Measurable g) (cq cp : ℝ) (w : Nat → ℝ≥0∞) :
    Measurable (randomizedHMC m c ell g cq cp w) :=
  Common.mix_measurable _ _ (fun n => hmc_measurable m (withLength c n) ell hell g hg cq cp)

theorem randomizedHMC_probability (c : Config d) (ell : Vec d → ℝ) (hell : Measurable ell)
    (g : Vec d → Vec d) (hg : Measurable g) (cq cp : ℝ) (w : Nat → ℝ≥0∞)
    (hw : ∑' n, w n = 1)
    (hMomentum : IsProbabilityMeasure (m.withDensity (scaledExp cp (fun p => -kinetic c p))))
    (q : Vec d) : IsProbabilityMeasure (randomizedHMC m c ell g cq cp w q) :=
  Common.mix_probability _ _ hw (fun n x =>
    hmc_probability m (withLength c n) ell hell g hg cq cp hMomentum x) q

theorem randomizedHMC_invariant (c : Config d) (ell : Vec d → ℝ) (hell : Measurable ell)
    (g : Vec d → Vec d) (hg : Measurable g) (cq cp : ℝ) (hq : 0 < cq) (hp : 0 < cp)
    (w : Nat → ℝ≥0∞) (hw : ∑' n, w n = 1)
    (hMomentum : IsProbabilityMeasure (m.withDensity (scaledExp cp (fun p => -kinetic c p)))) :
    (m.withDensity (scaledExp cq ell)).bind (randomizedHMC m c ell g cq cp w) =
      m.withDensity (scaledExp cq ell) :=
  Common.mix_invariant _ _ _ hw
    (fun n => hmc_measurable m (withLength c n) ell hell g hg cq cp)
    (fun n => hmc_invariant m (withLength c n) ell hell g hg cq cp hq hp hMomentum)

/-- Normalizing any finite, nonzero exponential integral. This is a general
lemma; finiteness of arbitrary user targets is not decidable here. -/
def normalizer {X : Type*} [MeasurableSpace X] (μ : Measure X) (f : X → ℝ) : ℝ :=
  (∫⁻ x, ENNReal.ofReal (Real.exp (f x)) ∂μ).toReal⁻¹

theorem normalizer_positive {X : Type*} [MeasurableSpace X] (μ : Measure X) (f : X → ℝ)
    (h0 : (∫⁻ x, ENNReal.ofReal (Real.exp (f x)) ∂μ) ≠ 0)
    (ht : (∫⁻ x, ENNReal.ofReal (Real.exp (f x)) ∂μ) ≠ ∞) :
    0 < normalizer μ f := inv_pos.mpr (ENNReal.toReal_pos h0 ht)

theorem normalized_exponential_probability {X : Type*} [MeasurableSpace X] (μ : Measure X)
    (f : X → ℝ) (hf : Measurable f)
    (h0 : (∫⁻ x, ENNReal.ofReal (Real.exp (f x)) ∂μ) ≠ 0)
    (ht : (∫⁻ x, ENNReal.ofReal (Real.exp (f x)) ∂μ) ≠ ∞) :
    IsProbabilityMeasure (μ.withDensity (scaledExp (normalizer μ f) f)) := by
  constructor
  rw [withDensity_apply _ MeasurableSet.univ, Measure.restrict_univ]
  simp only [scaledExp, ENNReal.ofReal_mul (le_of_lt (normalizer_positive μ f h0 ht))]
  have he : Measurable (fun x => ENNReal.ofReal (Real.exp (f x))) :=
    (Real.continuous_exp.measurable.comp hf).ennreal_ofReal
  rw [lintegral_const_mul _ he, normalizer, ENNReal.ofReal_inv_of_pos (ENNReal.toReal_pos h0 ht),
    ENNReal.ofReal_toReal ht, ENNReal.inv_mul_cancel h0 ht]

end SamplerProofs.HMC
