module

public import SamplerProofs.Numerical.FloatCertificate

/-! Concrete executable examples and a resonance counterexample. These closed
claims are checked by the kernel, not by native_decide. -/
@[expose] public section

namespace SamplerProofs.HMC

open Numerical

def gaussianDensity (q : FVec 1) : Float × FVec 1 :=
  (-(0.5 : Float) * q 0 * q 0, fun i => -q i)

def gaussianRationalGradient (q : Coordinates 1 ℚ) : Coordinates 1 ℚ := fun i => -q i

def gaussianFloatExample : FloatResult 1 :=
  floatTransition gaussianDensity (fun _ => 1.0) (fun _ => 0.0) (fun _ => 1.0) 1.0 1 (-1.0)

/-- A one-step Gaussian trajectory lands at q = 1/2 and is accepted. -/
theorem gaussian_float_example_accepted : gaussianFloatExample.status = .accepted := by
  decide +kernel

theorem gaussian_float_example_position : (gaussianFloatExample.position 0).toBits = 0x3fe0000000000000 := by
  decide +kernel

/-- The complete computed phase agrees exactly with rational leapfrog for
this binary-exact Gaussian example. -/
theorem gaussian_float_phase_certificate :
    (match floatTrajectory gaussianDensity 0.5 1.0 (fun _ => 1.0) 1
      (fun _ => 1.0, fun _ => 0.0) with
    | none => false
    | some z => checkPhase z
        (rationalTrajectory (1/2) 1 (fun _ => 1) gaussianRationalGradient 1
          (fun _ => 1, fun _ => 0)) 0) = true := by
  decide +kernel

/-- A large momentum leads to nonfinite kinetic energy; the state is not moved. -/
theorem gaussian_float_overflow_rejected :
    (floatTransition gaussianDensity (fun _ => 1.0)
      (fun _ => Float.ofBits 0x7fefffffffffffff) (fun _ => 1.0) 1.0 1 (-1.0)).status =
      .invalidTrajectory := by
  decide +kernel

/-- The exact Gaussian leapfrog at epsilon=1 and unit mass has this linear map. -/
def resonantStep (z : ℚ × ℚ) : ℚ × ℚ :=
  (z.1 / 2 + z.2, -(3/4) * z.1 + z.2 / 2)

theorem resonant_six (q p : ℚ) :
    resonantStep (resonantStep (resonantStep (resonantStep (resonantStep (resonantStep (q,p)))))) = (q,p) := by
  apply Prod.ext
  · simp only [resonantStep]; ring
  · simp only [resonantStep]; ring

end SamplerProofs.HMC
