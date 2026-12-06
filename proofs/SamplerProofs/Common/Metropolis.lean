module

public import Mathlib.Algebra.Order.GroupWithZero.Basic

/-! # Metropolis acceptance weights

MH-001 proves a pointwise algebraic identity for positive density values.
The measure-theoretic detailed-balance theorem additionally requires a
measurable involutive volume-preserving proposal. That theorem and HMC
posterior invariance remain separate proof obligations.
-/
@[expose] public section

namespace SamplerProofs.Common

-- The identity needs only ordered multiplicative algebra, not real-specific calculus.
variable {K : Type*} [CommGroupWithZero K] [LinearOrder K] [MulPosReflectLT K]

/-- The probability of moving, multiplied by the current density. -/
theorem weighted_acceptance (a b : K) (ha : 0 < a) :
    a * min 1 (b / a) = min a b := by
  by_cases h : b ≤ a
  · have h' : b / a ≤ 1 := (div_le_iff₀ ha).2 (by simpa using h)
    rw [min_eq_right h', min_eq_right h]
    rw [← mul_div_assoc, mul_div_cancel_left₀ b (ne_of_gt ha)]
  · have h' : a ≤ b := le_of_lt (lt_of_not_ge h)
    have h'' : 1 ≤ b / a := (le_div_iff₀ ha).2 (by simpa using h')
    rw [min_eq_left h'', min_eq_left h', mul_one]

/-- MH-001: accepted density weights are symmetric. -/
theorem acceptance_weight_symmetric (a b : K) (ha : 0 < a) (hb : 0 < b) :
    a * min 1 (b / a) = b * min 1 (a / b) := by
  rw [weighted_acceptance a b ha, weighted_acceptance b a hb, min_comm]

end SamplerProofs.Common
