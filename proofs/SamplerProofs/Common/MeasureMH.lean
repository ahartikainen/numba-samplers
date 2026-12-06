module

public import Mathlib.MeasureTheory.Measure.WithDensity
public import Mathlib.MeasureTheory.Measure.GiryMonad

/-! Exact Metropolis transitions for measurable, volume-preserving involutions.
The algorithm is the two-atom probability measure, not an assumed invariant
kernel. The density must be finite and strictly positive everywhere. -/
@[expose] public noncomputable section

open MeasureTheory
open scoped ENNReal

namespace SamplerProofs.Common

variable {X : Type*} [MeasurableSpace X]

/-- The probability of accepting the deterministic proposal. -/
def accept (r : X → ℝ≥0∞) (T : X → X) (x : X) : ℝ≥0∞ :=
  min 1 (r (T x) / r x)

/-- Complete phase-space accept/reject transition. -/
def mh (r : X → ℝ≥0∞) (T : X → X) (x : X) : Measure X :=
  accept r T x • Measure.dirac (T x) + (1 - accept r T x) • Measure.dirac x

omit [MeasurableSpace X] in
theorem accept_le_one (r : X → ℝ≥0∞) (T : X → X) (x : X) : accept r T x ≤ 1 :=
  min_le_left _ _

theorem accept_measurable (r : X → ℝ≥0∞) (T : X → X) (hr : Measurable r)
    (hT : Measurable T) : Measurable (accept r T) := by
  exact measurable_const.min ((hr.comp hT).div hr)

theorem mh_probability (r : X → ℝ≥0∞) (T : X → X) (x : X) :
    IsProbabilityMeasure (mh r T x) := by
  constructor
  simp only [mh, add_apply, smul_apply, smul_eq_mul, measure_univ,
    mul_one]
  exact add_tsub_cancel_of_le (accept_le_one r T x)

theorem mh_measurable (r : X → ℝ≥0∞) (T : X → X) (hr : Measurable r)
    (hT : Measurable T) : Measurable (mh r T) := by
  apply Measure.measurable_of_measurable_coe
  intro s hs
  simp only [mh, add_apply, smul_apply, smul_eq_mul, Measure.dirac_apply' _ hs]
  exact ((accept_measurable r T hr hT).mul ((measurable_const.indicator hs).comp hT)).add
    ((measurable_const.sub (accept_measurable r T hr hT)).mul (measurable_const.indicator hs))

/-- Accepted density weight. -/
def weight (r : X → ℝ≥0∞) (T : X → X) (x : X) : ℝ≥0∞ := min (r x) (r (T x))

theorem weight_measurable (r : X → ℝ≥0∞) (T : X → X) (hr : Measurable r)
    (hT : Measurable T) : Measurable (weight r T) := hr.min (hr.comp hT)

omit [MeasurableSpace X] in
theorem accept_weight (r : X → ℝ≥0∞) (T : X → X) (x : X)
    (h0 : r x ≠ 0) (ht : r x ≠ ∞) : r x * accept r T x = weight r T x := by
  rw [accept, mul_min, mul_one, ENNReal.mul_div_cancel h0 ht, weight]

omit [MeasurableSpace X] in
theorem weight_symmetric (r : X → ℝ≥0∞) (T : X → X) (hi : Function.Involutive T) (x : X) :
    weight r T (T x) = weight r T x := by
  simp [weight, hi x, min_comm]

/-- The accepted portion is unchanged by the proposal. This proves the change
of variables step, using the actual density weight, not an invariance assumption. -/
theorem accepted_integral (m : Measure X) (r : X → ℝ≥0∞) (T : X → X)
    (hr : Measurable r) (hp : MeasurePreserving T m m) (hi : Function.Involutive T)
    (f : X → ℝ≥0∞) (hf : Measurable f) :
    ∫⁻ x, weight r T x * f (T x) ∂m = ∫⁻ x, weight r T x * f x ∂m := by
  have hfun : (fun x => weight r T x * f (T x)) =
      (fun x => (weight r T x * f x)) ∘ T := by
    funext x
    simp [weight_symmetric r T hi x]
  rw [hfun]
  exact hp.lintegral_comp ((weight_measurable r T hr hp.measurable).mul hf)

/-- Invariance of the actual two-atom phase-space transition. -/
theorem mh_invariant (m : Measure X) (r : X → ℝ≥0∞) (T : X → X)
    (hr : Measurable r) (h0 : ∀ x, r x ≠ 0) (ht : ∀ x, r x ≠ ∞)
    (hp : MeasurePreserving T m m) (hi : Function.Involutive T) :
    (m.withDensity r).bind (mh r T) = m.withDensity r := by
  ext s hs
  let I : X → ℝ≥0∞ := s.indicator 1
  have hI : Measurable I := measurable_const.indicator hs
  have hw := weight_measurable r T hr hp.measurable
  have hstep : ∀ x, r x * mh r T x s =
      weight r T x * I (T x) + (r x - weight r T x) * I x := by
    intro x
    simp only [mh, add_apply, smul_apply, smul_eq_mul, Measure.dirac_apply' _ hs,
      I, mul_add, ← mul_assoc]
    rw [ENNReal.mul_sub (fun _ _ => ht x), mul_one, accept_weight r T x (h0 x) (ht x)]
  have hmhs : Measurable (fun x => mh r T x s) :=
    (Measure.measurable_coe hs).comp (mh_measurable r T hr hp.measurable)
  rw [Measure.bind_apply hs (mh_measurable r T hr hp.measurable).aemeasurable,
    lintegral_withDensity_eq_lintegral_mul m hr hmhs]
  calc
    _ = ∫⁻ x, weight r T x * I (T x) + (r x - weight r T x) * I x ∂m :=
      lintegral_congr hstep
    _ = (∫⁻ x, weight r T x * I (T x) ∂m) +
        ∫⁻ x, (r x - weight r T x) * I x ∂m :=
      lintegral_add_left (hw.mul (hI.comp hp.measurable)) _
    _ = (∫⁻ x, weight r T x * I x ∂m) + ∫⁻ x, (r x - weight r T x) * I x ∂m := by
      rw [accepted_integral m r T hr hp hi I hI]
    _ = ∫⁻ x, weight r T x * I x + (r x - weight r T x) * I x ∂m :=
      (lintegral_add_left (hw.mul hI) _).symm
    _ = ∫⁻ x, r x * I x ∂m := by
      apply lintegral_congr
      intro x
      rw [← add_mul, add_tsub_cancel_of_le (show weight r T x ≤ r x from min_le_left _ _)]
    _ = (m.withDensity r) s := by
      change (∫⁻ x, (r * I) x ∂m) = _
      rw [← lintegral_withDensity_eq_lintegral_mul m hr hI]
      exact lintegral_indicator_one hs

end SamplerProofs.Common
