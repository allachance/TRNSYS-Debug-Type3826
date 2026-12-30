## TRNSYS Type3826: raises a warning or an error when an input meets a trigger condition.

{.used.} # Only adds TYPE3826 to the DLL exports; nothing imports a symbol from it.

import ../../vendor/trnsys

proc TYPE3826() {.cdecl, exportc: "TYPE3826", dynlib.} =
  ## Debug: flags each input that meets the trigger condition, once per converged timestep.
  # ------------------------------------------------------------
  # VERSION
  # ------------------------------------------------------------
  if getIsVersionSigningTime() != 0:
    setTypeVersion(17)
    return

  # ------------------------------------------------------------
  # END OF SIMULATION
  # ------------------------------------------------------------
  # The last timestep was already checked by its end-of-timestep call.
  if getIsLastCallOfSimulation() != 0:
    return

  # ------------------------------------------------------------
  # END OF TIMESTEP
  # ------------------------------------------------------------
  # Inputs are checked once the timestep has converged, not on every iteration.
  if getIsEndOfTimestep() != 0:
    let
      severity = if int(getParameterValue(1)) == 1: "Warning" else: "Fatal"
      triggerMode = int(getParameterValue(2))
      triggerValue = getParameterValue(3)

    for index in 1 .. getNumberOfInputs():
      let
        value = getInputValue(index)
        triggered =
          case triggerMode
          of 1: value == triggerValue
          of 2: value > triggerValue
          else: value < triggerValue
      if triggered:
        foundBadInput(index, severity, "Debug flag triggered")
    return

  # ------------------------------------------------------------
  # INITIALIZATION
  # ------------------------------------------------------------
  if getIsFirstCallOfSimulation() != 0:
    setNumberOfParameters(3)
    setNumberOfInputs(getNumberOfInputs())
    setNumberOfDerivatives(0)
    setNumberOfOutputs(0)
    setIterationMode(3)
    setNumberStoredVariables(0, 0)
    setNumberOfDiscreteControls(0)
    return

  # ------------------------------------------------------------
  # START OF SIMULATION
  # ------------------------------------------------------------
  if getIsStartTime() != 0:
    if int(getParameterValue(1)) notin 1..2:
      foundBadParameter(1, "Fatal", "Flag mode must be 1 (warning) or 2 (error)")
    if int(getParameterValue(2)) notin 1..3:
      foundBadParameter(2, "Fatal", "Trigger mode must be 1 (equal), 2 (greater) or 3 (smaller)")
    return
