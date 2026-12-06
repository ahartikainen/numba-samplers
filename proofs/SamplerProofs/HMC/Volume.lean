module

public import SamplerProofs.HMC.Leapfrog
public import Mathlib.MeasureTheory.Group.Prod

/-! Volume preservation of the actual leapfrog shears. No differentiability or
Jacobian assumption is needed: translating one coordinate conditional on the
other preserves product Haar measure. -/
@[expose] public section

open MeasureTheory

namespace SamplerProofs.HMC

variable {V : Type*} [AddCommGroup V] [MeasurableSpace V]
  [MeasurableAdd₂ V] [MeasurableNeg V]
variable (m : Measure V) [SFinite m] [m.IsAddLeftInvariant] [m.IsNegInvariant]

omit [MeasurableNeg V] [m.IsNegInvariant] in
theorem kick_preserves (f : V → V) (hf : Measurable f) :
    MeasurePreserving (kick f) (m.prod m) (m.prod m) := by
  apply (MeasurePreserving.id m).skew_product (g := fun q p => p + f q)
  · exact measurable_snd.add (hf.comp measurable_fst)
  · exact Filter.Eventually.of_forall (fun q => map_add_right_eq_self m (f q))

omit [MeasurableNeg V] [m.IsNegInvariant] in
theorem drift_preserves (v : V → V) (hv : Measurable v) :
    MeasurePreserving (drift v) (m.prod m) (m.prod m) := by
  have h := (Measure.measurePreserving_swap (μ := m) (ν := m)).comp
    ((kick_preserves m v hv).comp (Measure.measurePreserving_swap (μ := m) (ν := m)))
  exact h

omit [MeasurableAdd₂ V] [m.IsAddLeftInvariant] in
theorem flip_preserves : MeasurePreserving (flip : Phase V → Phase V) (m.prod m) (m.prod m) :=
  (MeasurePreserving.id m).prod (Measure.measurePreserving_neg m)

omit [MeasurableNeg V] [m.IsNegInvariant] in
theorem step_preserves (f v : V → V) (hf : Measurable f) (hv : Measurable v) :
    MeasurePreserving (step f v) (m.prod m) (m.prod m) :=
  (kick_preserves m f hf).comp ((drift_preserves m v hv).comp (kick_preserves m f hf))

omit [MeasurableNeg V] [m.IsNegInvariant] in
theorem trajectory_preserves (f v : V → V) (hf : Measurable f) (hv : Measurable v) (n : Nat) :
    MeasurePreserving (trajectory f v n) (m.prod m) (m.prod m) := by
  induction n with
  | zero => exact MeasurePreserving.id _
  | succ n ih => exact (step_preserves m f v hf hv).comp ih

theorem proposal_preserves (f v : V → V) (hf : Measurable f) (hv : Measurable v) (n : Nat) :
    MeasurePreserving (fun z => flip (trajectory f v n z)) (m.prod m) (m.prod m) :=
  (flip_preserves m).comp (trajectory_preserves m f v hf hv n)

end SamplerProofs.HMC
