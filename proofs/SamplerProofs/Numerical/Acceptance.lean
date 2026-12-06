module

public import SamplerProofs.Numerical.Bounds

/-! Metropolis acceptance on the real specification, and numerical error
bounds for the log comparison and the ideal acceptance probability. -/
@[expose] public noncomputable section

namespace SamplerProofs.Numerical

/-- Ideal Metropolis probability for an energy increase. -/
def probability (delta : ℝ) : ℝ := Real.exp (-max 0 delta)

theorem probability_eq_min (delta : ℝ) : probability delta = min 1 (Real.exp (-delta)) := by
  by_cases h : 0 ≤ delta
  · rw [probability, max_eq_right h, min_eq_right (Real.exp_le_one_iff.mpr (neg_nonpos.mpr h))]
  · have h' : delta ≤ 0 := le_of_lt (lt_of_not_ge h)
    rw [probability, max_eq_left h', neg_zero, Real.exp_zero,
      min_eq_left (by rw [← Real.exp_zero]; exact Real.exp_le_exp.mpr (neg_nonneg.mpr h'))]

/-- Exactly the log-space test used by the executable reference, for U in
(0,1). Here logU is ideal and exp(logU) represents the uniform draw. -/
theorem log_accept_equiv (logU delta : ℝ) :
    Real.exp logU < probability delta ↔ logU < -max 0 delta := Real.exp_lt_exp

theorem max_zero_lipschitz (x y : ℝ) : |max 0 x - max 0 y| ≤ |x-y| := by
  by_cases hx : 0 ≤ x <;> by_cases hy : 0 ≤ y
  · rw [max_eq_right hx, max_eq_right hy]
  · have hy' : y ≤ 0 := le_of_lt (lt_of_not_ge hy)
    rw [max_eq_right hx, max_eq_left hy', sub_zero, abs_of_nonneg hx,
      abs_of_nonneg (sub_nonneg.mpr (le_trans hy' hx))]
    linarith
  · have hx' : x ≤ 0 := le_of_lt (lt_of_not_ge hx)
    rw [max_eq_left hx', max_eq_right hy, zero_sub, abs_neg, abs_of_nonneg hy,
      abs_of_nonpos (sub_nonpos.mpr (le_trans hx' hy))]
    linarith
  · rw [max_eq_left (le_of_lt (lt_of_not_ge hx)), max_eq_left (le_of_lt (lt_of_not_ge hy)),
      sub_self, abs_zero]
    exact abs_nonneg _

/-- The probability function is 1-Lipschitz on the real line. -/
theorem probability_lipschitz (x y : ℝ) : |probability x - probability y| ≤ |x-y| := by
  have expBound (a b : ℝ) (ha : a ≤ 0) (hb : b ≤ a) :
      Real.exp a - Real.exp b ≤ a-b := by
    have h := Real.add_one_le_exp (b-a)
    have he : Real.exp a ≤ 1 := Real.exp_le_one_iff.mpr ha
    have hz : 0 ≤ 1 - Real.exp (b-a) := sub_nonneg.mpr (Real.exp_le_one_iff.mpr (sub_nonpos.mpr hb))
    calc
      _ = Real.exp a * (1 - Real.exp (b-a)) := by
        rw [mul_sub, mul_one, ← Real.exp_add, show a + (b-a) = b by ring]
      _ ≤ 1 * (1 - Real.exp (b-a)) := mul_le_mul_of_nonneg_right he hz
      _ ≤ _ := by linarith
  have hmax := max_zero_lipschitz x y
  unfold probability
  by_cases h : max 0 x ≤ max 0 y
  · have hh : -max 0 y ≤ -max 0 x := neg_le_neg h
    rw [abs_of_nonneg (sub_nonneg.mpr (Real.exp_le_exp.mpr hh))]
    have h' := expBound (-max 0 x) (-max 0 y) (neg_nonpos.mpr (le_max_left _ _)) hh
    rw [abs_of_nonpos (sub_nonpos.mpr h)] at hmax
    linarith
  · have h' : max 0 y ≤ max 0 x := le_of_lt (lt_of_not_ge h)
    have hh : -max 0 x ≤ -max 0 y := neg_le_neg h'
    rw [abs_of_nonpos (sub_nonpos.mpr (Real.exp_le_exp.mpr hh))]
    have h'' := expBound (-max 0 y) (-max 0 x) (neg_nonpos.mpr (le_max_left _ _)) hh
    rw [abs_of_nonneg (sub_nonneg.mpr h')] at hmax
    linarith

/-- A computed energy and log uniform have the same acceptance decision if
the exact comparison is farther from its boundary than the error budget. -/
theorem acceptance_stable (delta approxDelta logU approxLogU eD eU : ℝ)
    (hd : |approxDelta - delta| ≤ eD) (hu : |approxLogU - logU| ≤ eU)
    (margin : eD + eU < |logU + max 0 delta|) :
    (approxLogU < -max 0 approxDelta) ↔ (logU < -max 0 delta) := by
  have hm := (max_zero_lipschitz approxDelta delta).trans hd
  have hdiff : |(approxLogU + max 0 approxDelta) - (logU + max 0 delta)| ≤ eD + eU := by
    rw [show (approxLogU + max 0 approxDelta) - (logU + max 0 delta) =
        (approxLogU - logU) + (max 0 approxDelta - max 0 delta) by ring]
    exact (abs_add_le _ _).trans (by linarith)
  have hpair := abs_le.mp hdiff
  by_cases h : logU + max 0 delta < 0
  · rw [abs_of_neg h] at margin
    constructor <;> intro _ <;> linarith
  · rw [abs_of_nonneg (le_of_not_gt h)] at margin
    constructor <;> intro hh
    · exfalso; linarith
    · exfalso; linarith

end SamplerProofs.Numerical
