module

public import SamplerProofs.Common.Position

/-! State-independent selection among probability-preserving transitions.
This covers randomized trajectory lengths, but not a state-dependent NUTS
termination rule. -/
@[expose] public noncomputable section

open MeasureTheory
open scoped ENNReal

namespace SamplerProofs.Common

variable {X J : Type*} [MeasurableSpace X] [Countable J]

def mix (w : J → ℝ≥0∞) (K : J → X → Measure X) (x : X) : Measure X :=
  Measure.sum (fun j => w j • K j x)

theorem mix_measurable (w : J → ℝ≥0∞) (K : J → X → Measure X)
    (hK : ∀ j, Measurable (K j)) : Measurable (mix w K) := by
  apply Measure.measurable_of_measurable_coe
  intro s hs
  simp only [mix, Measure.sum_apply _ hs, smul_apply, smul_eq_mul]
  exact Measurable.tsum (fun j => ((Measure.measurable_coe hs).comp (hK j)).const_mul (w j))

omit [Countable J] in
theorem mix_probability (w : J → ℝ≥0∞) (K : J → X → Measure X)
    (hw : ∑' j, w j = 1) (hK : ∀ j x, IsProbabilityMeasure (K j x)) (x : X) :
    IsProbabilityMeasure (mix w K x) := by
  constructor
  simp only [mix, Measure.sum_apply _ MeasurableSet.univ, smul_apply, smul_eq_mul]
  have he : ∀ j, w j * K j x Set.univ = w j := by
    intro j
    have := hK j x
    rw [measure_univ, mul_one]
  simpa only [he] using hw

theorem mix_invariant (π : Measure X) (w : J → ℝ≥0∞) (K : J → X → Measure X)
    (hw : ∑' j, w j = 1) (hm : ∀ j, Measurable (K j))
    (hi : ∀ j, π.bind (K j) = π) : π.bind (mix w K) = π := by
  ext s hs
  rw [Measure.bind_apply hs (mix_measurable w K hm).aemeasurable]
  simp only [mix, Measure.sum_apply _ hs, smul_apply, smul_eq_mul]
  have hmeas : ∀ j, Measurable (fun x => w j * K j x s) :=
    fun j => ((Measure.measurable_coe hs).comp (hm j)).const_mul (w j)
  rw [lintegral_tsum (fun j => (hmeas j).aemeasurable)]
  have he : ∀ j, (∫⁻ x, w j * K j x s ∂π) = w j * π s := by
    intro j
    have h : Measurable (fun x => K j x s) := (Measure.measurable_coe hs).comp (hm j)
    rw [lintegral_const_mul _ h,
      ← Measure.bind_apply hs (hm j).aemeasurable, hi j]
  simp_rw [he]
  rw [ENNReal.tsum_mul_right, hw, one_mul]

end SamplerProofs.Common
