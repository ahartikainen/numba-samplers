module

public import SamplerProofs.HMC.Algorithm

/-! Executable arithmetic reference. The same stage functions specialize to
real numbers (formal specification) and Lean's IEEE binary64 Float model.
Random inputs are explicit: no PRNG or log/exp implementation is trusted as
part of the mathematical proof. -/
@[expose] public section

namespace SamplerProofs.HMC

abbrev Coordinates (d : Nat) (A : Type) := Fin d → A

variable {d : Nat} {A : Type}

/-- The order of scalar arithmetic is deliberate. -/
def kickCore [Add A] [Mul A] (half : A) (qGrad p : Coordinates d A) : Coordinates d A :=
  fun i => p i + half * qGrad i

def driftCore [Add A] [Mul A] (eps : A) (invMass q p : Coordinates d A) : Coordinates d A :=
  fun i => q i + (eps * invMass i) * p i

def stepCore [Add A] [Mul A] (half eps : A) (invMass : Coordinates d A)
    (g : Coordinates d A → Coordinates d A) (z : Coordinates d A × Coordinates d A) :
    Coordinates d A × Coordinates d A :=
  let p := kickCore half (g z.1) z.2
  let q := driftCore eps invMass z.1 p
  (q, kickCore half (g q) p)

/-- The scalar operation sequence agrees with the proven exact step. -/
theorem real_stepCore_eq (c : Config d) (g : Vec d → Vec d) (z : Phase (Vec d)) :
    stepCore (c.epsilon / 2) c.epsilon c.invMass g z =
      step (halfForce c g) (velocity c) z := by
  rfl

abbrev FVec (d : Nat) := Coordinates d Float
abbrev FloatPhase (d : Nat) := FVec d × FVec d

def finite (x : FVec d) : Bool := (List.finRange d).all (fun i => (x i).isFinite)

/-- Log density and gradient at an unconstrained position. -/
abbrev FloatDensity (d : Nat) := FVec d → Float × FVec d

/-- Deterministic reference integrator, with every nonfinite stage rejected. -/
def floatTrajectory (density : FloatDensity d) (half eps : Float) (invMass : FVec d) :
    Nat → FloatPhase d → Option (FloatPhase d)
  | 0, z => some z
  | n + 1, z => do
    let (lp, g) := density z.1
    if !(lp.isFinite && finite g && finite z.1 && finite z.2) then none else do
      let ph := kickCore half g z.2
      let q := driftCore eps invMass z.1 ph
      if !(finite ph && finite q) then none else do
        let (lpNew, gNew) := density q
        if !(lpNew.isFinite && finite gNew) then none else do
          let p := kickCore half gNew ph
          if !(finite p) then none else floatTrajectory density half eps invMass n (q, p)

/-- Left-to-right sum (no reassociation or fastmath). -/
def floatKinetic (invMass p : FVec d) : Float :=
  (0.5 : Float) * (List.finRange d).foldl (fun s i => s + (p i * invMass i) * p i) 0.0

inductive FloatStatus where
  | accepted
  | rejected
  | invalidInput
  | invalidTrajectory
  deriving Repr, DecidableEq

structure FloatResult (d : Nat) where
  position : FVec d
  status : FloatStatus
  energyError : Option Float

def result (q : FVec d) (status : FloatStatus) (delta : Option Float := none) : FloatResult d :=
  ⟨q, status, delta⟩

/-- HMC transition with externally supplied independent momentum and log(U).
The uniform is specified on (0,1); log(U) must be finite and negative.
We use log-space acceptance so no exp or log is evaluated here. The exact
probability theorem uses an ideal continuous uniform, not a PRNG. -/
def floatTransition (density : FloatDensity d) (q p invMass : FVec d)
    (eps : Float) (steps : Nat) (logU : Float) : FloatResult d :=
  if !(eps.isFinite && eps > 0.0 && steps > 0 && logU.isFinite && logU < 0.0 &&
      finite q && finite p && finite invMass && (List.finRange d).all (fun i => invMass i > 0.0)) then
    result q .invalidInput
  else
    let (lp, g) := density q
    if !(lp.isFinite && finite g) then result q .invalidInput else
      match floatTrajectory density (eps / 2.0) eps invMass steps (q, p) with
      | none => result q .invalidTrajectory
      | some (qNew, pNew) =>
        let lpNew := (density qNew).1
        let delta := (lp - lpNew) + (floatKinetic invMass (fun i => -pNew i) - floatKinetic invMass p)
        if !delta.isFinite then result q .invalidTrajectory else
          if logU < -(max 0.0 delta) then result qNew .accepted (some delta)
          else result q .rejected (some delta)

end SamplerProofs.HMC
