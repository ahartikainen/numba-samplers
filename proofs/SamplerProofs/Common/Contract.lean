module

public import SamplerProofs.Common.Position

/-! Independent minimum contract for an ideal MCMC transition. This contract
requires a concrete probability kernel and invariant probability law. It does
not require reversibility, which is not universal among MCMC algorithms.
Convergence and numerical implementation correctness are separate contracts. -/
@[expose] public section

open MeasureTheory

namespace SamplerProofs.Common

variable {X : Type*} [MeasurableSpace X]

structure MarkovContract (π : Measure X) (K : X → Measure X) : Prop where
  targetProbability : IsProbabilityMeasure π
  measurable : Measurable K
  probability : ∀ x, IsProbabilityMeasure (K x)
  invariant : π.bind K = π

end SamplerProofs.Common
