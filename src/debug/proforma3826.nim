## Proforma of Type3826, which `src/proformas.nim` writes.

import ../../vendor/trncode

let proforma* = newProforma(
  name = "Debug Trigger",
  typeNumber = 3826,
  author = "Alex Lachance",
  organization = "Independent Developer",
  editor = "NA",
  creationDate = "Aug 01, 2025",
  modificationDate = "Dec 30, 2026",
  mode = "conventional",
  validation = @["qualitative", "in_assembly"],
  maxInstance = 9999,
  details =
    "Type3826 compares each input to a trigger value, and raises a warning or an error in the TRNSYS log for each one " &
    "that meets the trigger condition.\n" &
    "\n" &
    "Inputs are checked once per timestep, after it has converged. The start time is not checked.")

proforma.add("parameter", "Flag Mode", valueType = "integer", min = 1, max = 2, default = 2,
  definition =
    "What to raise when an input meets the condition.\n" &
    "(1): A warning; the simulation goes on.\n" &
    "(2): An error, which stops the simulation.")
proforma.add("parameter", "Trigger Mode", valueType = "integer", min = 1, max = 3, default = 1,
  definition =
    "The condition.\n" &
    "(1): The input is exactly equal to the trigger value.\n" &
    "(2): The input is greater than the trigger value.\n" &
    "(3): The input is smaller than the trigger value.")
proforma.add("parameter", "Trigger Value", valueType = "real", default = 0, definition = "Value to compare each input to.")
proforma.add("input", "Input", valueType = "real", default = 0, definition = "Value to check.")
proforma.addCycle("input", ["Input"], question = "Number of Inputs", min = some(1), max = some(1000))
