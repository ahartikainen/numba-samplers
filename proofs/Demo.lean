import SamplerProofs

open SamplerProofs.HMC
open SamplerProofs.Numerical

def main : IO Unit := do
  let r := gaussianFloatExample
  IO.println s!"Status: {repr r.status}"
  IO.println s!"Position: {r.position 0}"
  IO.println s!"Energy error: {r.energyError}"
  IO.println s!"Rounding error <= 1: {checkBinary (· + ·) (· + ·) (Float.ofBits 0x3ff0000000000000) (Float.ofBits 0x4340000000000000) 1}"
