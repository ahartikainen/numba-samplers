module

public import SamplerProofs.Common.MeasureMH

/-! Independent momentum refreshment followed by a phase-space Markov move
and momentum marginalization. -/
@[expose] public noncomputable section

open MeasureTheory
open scoped ENNReal

namespace SamplerProofs.Common

variable {Q P : Type*} [MeasurableSpace Q] [MeasurableSpace P]

/-- The actual position kernel: draw p from ν, perform the phase-space move,
then discard p. -/
def positionMove (ν : Measure P) (K : Q × P → Measure (Q × P)) (q : Q) : Measure Q :=
  ν.bind (fun p => (K (q, p)).map Prod.fst)

theorem positionMove_measurable (ν : Measure P) [SFinite ν]
    (K : Q × P → Measure (Q × P)) (hK : Measurable K) :
    Measurable (positionMove ν K) := by
  apply Measure.measurable_of_measurable_coe
  intro s hs
  have h : Measurable (fun z : Q × P => K z (Prod.fst ⁻¹' s)) :=
    (Measure.measurable_coe (measurable_fst hs)).comp hK
  have hEq : (fun q => positionMove ν K q s) = fun q => ∫⁻ p, K (q, p) (Prod.fst ⁻¹' s) ∂ν := by
    funext q
    rw [positionMove, Measure.bind_apply hs]
    · simp_rw [Measure.map_apply measurable_fst hs]
    · exact ((Measure.measurable_map Prod.fst measurable_fst).comp
        (hK.comp (measurable_const.prodMk measurable_id))).aemeasurable
  rw [hEq]
  exact h.lintegral_prod_right'

theorem positionMove_probability (ν : Measure P) [IsProbabilityMeasure ν]
    (K : Q × P → Measure (Q × P)) (hK : Measurable K)
    (hprob : ∀ z, IsProbabilityMeasure (K z)) (q : Q) :
    IsProbabilityMeasure (positionMove ν K q) := by
  constructor
  rw [positionMove, Measure.bind_apply MeasurableSet.univ]
  · have h : ∀ p, (K (q, p)).map Prod.fst Set.univ = 1 := by
      intro p
      have := hprob (q, p)
      rw [Measure.map_apply measurable_fst MeasurableSet.univ, Set.preimage_univ, measure_univ]
    simp_rw [h]
    simp
  · exact ((Measure.measurable_map Prod.fst measurable_fst).comp
      (hK.comp (measurable_const.prodMk measurable_id))).aemeasurable

/-- Tonelli identifies the refreshed position transition with the marginal
of the phase-space transition applied to the product input law. -/
theorem positionMove_bind (π : Measure Q) (ν : Measure P) [SFinite ν]
    (K : Q × P → Measure (Q × P)) (hK : Measurable K) :
    π.bind (positionMove ν K) = ((π.prod ν).bind K).map Prod.fst := by
  ext s hs
  have h : Measurable (fun z : Q × P => K z (Prod.fst ⁻¹' s)) :=
    (Measure.measurable_coe (measurable_fst hs)).comp hK
  rw [Measure.bind_apply hs (positionMove_measurable ν K hK).aemeasurable,
    Measure.map_apply measurable_fst hs,
    Measure.bind_apply (measurable_fst hs) hK.aemeasurable, lintegral_prod _ h.aemeasurable]
  apply lintegral_congr
  intro q
  rw [positionMove, Measure.bind_apply hs]
  · simp_rw [Measure.map_apply measurable_fst hs]
  · exact ((Measure.measurable_map Prod.fst measurable_fst).comp
      (hK.comp (measurable_const.prodMk measurable_id))).aemeasurable

/-- Independent refreshment and discarding the momentum preserve the position
marginal whenever the concrete phase-space move preserves the product law. -/
theorem positionMove_invariant (π : Measure Q) (ν : Measure P) [IsProbabilityMeasure ν]
    (K : Q × P → Measure (Q × P)) (hK : Measurable K)
    (hInv : (π.prod ν).bind K = π.prod ν) : π.bind (positionMove ν K) = π := by
  rw [positionMove_bind π ν K hK, hInv, Measure.map_fst_prod, measure_univ, one_smul]

end SamplerProofs.Common
