module

public import SamplerProofs.HMC.Randomized
public import SamplerProofs.Common.Contract

/-! Discharge the independent Markov contract for our concrete HMC functions.
The target and momentum normalizers are computed mathematically from their
integrals. Finiteness and nonzero mass are hypotheses, not hidden axioms. -/
@[expose] public noncomputable section

open MeasureTheory
open scoped ENNReal

namespace SamplerProofs.HMC

variable {d : Nat} (m : Measure (Vec d)) [SFinite m] [m.IsAddLeftInvariant] [m.IsNegInvariant]

/-- The probability target defined by the supplied log-density function. -/
def target (ell : Vec d → ℝ) : Measure (Vec d) :=
  m.withDensity (scaledExp (normalizer m ell) ell)

def normalizedHMC (c : Config d) (ell : Vec d → ℝ) (g : Vec d → Vec d) :
    Vec d → Measure (Vec d) :=
  hmc m c ell g (normalizer m ell) (normalizer m (fun p => -kinetic c p))

def normalizedRandomizedHMC (c : Config d) (ell : Vec d → ℝ) (g : Vec d → Vec d)
    (w : Nat → ℝ≥0∞) : Vec d → Measure (Vec d) :=
  randomizedHMC m c ell g (normalizer m ell) (normalizer m (fun p => -kinetic c p)) w

/-- The mathematical contract for a proper full-support target and a
normalizable quadratic momentum density. -/
structure IntegralsValid (c : Config d) (ell : Vec d → ℝ) : Prop where
  targetNonzero : (∫⁻ q, ENNReal.ofReal (Real.exp (ell q)) ∂m) ≠ 0
  targetFinite : (∫⁻ q, ENNReal.ofReal (Real.exp (ell q)) ∂m) ≠ ∞
  momentumNonzero : (∫⁻ p, ENNReal.ofReal (Real.exp (-kinetic c p)) ∂m) ≠ 0
  momentumFinite : (∫⁻ p, ENNReal.ofReal (Real.exp (-kinetic c p)) ∂m) ≠ ∞

/-- Required principal theorem: a specific normalized HMC algorithm
satisfies the independent MCMC contract. -/
theorem normalized_hmc_contract (c : Config d) (ell : Vec d → ℝ) (hell : Measurable ell)
    (g : Vec d → Vec d) (hg : Measurable g) (h : IntegralsValid m c ell) :
    Common.MarkovContract (target m ell) (normalizedHMC m c ell g) := by
  have hK : Measurable (fun p : Vec d => -kinetic c p) := (kinetic_measurable c).neg
  have hMomentum := normalized_exponential_probability m _ hK h.momentumNonzero h.momentumFinite
  have hq := normalizer_positive m ell h.targetNonzero h.targetFinite
  have hp := normalizer_positive m (fun p => -kinetic c p) h.momentumNonzero h.momentumFinite
  exact ⟨normalized_exponential_probability m ell hell h.targetNonzero h.targetFinite,
    hmc_measurable m c ell hell g hg _ _,
    fun q => hmc_probability m c ell hell g hg _ _ hMomentum q,
    hmc_invariant m c ell hell g hg _ _ hq hp hMomentum⟩

/-- The same contract for state-independent random trajectory lengths. -/
theorem normalized_randomized_hmc_contract (c : Config d) (ell : Vec d → ℝ)
    (hell : Measurable ell) (g : Vec d → Vec d) (hg : Measurable g)
    (w : Nat → ℝ≥0∞) (hw : ∑' n, w n = 1) (h : IntegralsValid m c ell) :
    Common.MarkovContract (target m ell) (normalizedRandomizedHMC m c ell g w) := by
  have hK : Measurable (fun p : Vec d => -kinetic c p) := (kinetic_measurable c).neg
  have hMomentum := normalized_exponential_probability m _ hK h.momentumNonzero h.momentumFinite
  have hq := normalizer_positive m ell h.targetNonzero h.targetFinite
  have hp := normalizer_positive m (fun p => -kinetic c p) h.momentumNonzero h.momentumFinite
  exact ⟨normalized_exponential_probability m ell hell h.targetNonzero h.targetFinite,
    randomizedHMC_measurable m c ell hell g hg _ _ w,
    randomizedHMC_probability m c ell hell g hg _ _ w hw hMomentum,
    randomizedHMC_invariant m c ell hell g hg _ _ hq hp w hw hMomentum⟩

end SamplerProofs.HMC
