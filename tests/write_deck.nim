## Writes `dck/test_deck.dck`, the deck that `test_deck.nim` runs, with TRNCode: `nimble test` runs it first.
##
## Git ignores the deck. Run `nimble deploy` first: TRNCode reads the proforma installed in TRNSYS Studio.
## Its name does not start with `t`, or `nimble test` would run it as a test.

import std/[os, strutils]

import ../vendor/trncode

const DeckDir = currentSourcePath().parentDir / "dck"

let deck = newDeck("Type3826 test: every trigger mode, as warnings")
deck.addControlCards()
deck["START"] = 0
deck["STOP"] = 4
deck["STEP"] = 1
deck.addEquations("Inputs", {"RISING": "TIME", "FALLING": "4 - TIME"})

# Units 2, 3 and 4, after the equations.
for (name, triggerMode) in {"Equal": 1, "Greater": 2, "Smaller": 3}:
  let debug = deck.addComponent("Type3826", name = name)
  debug.parameters["Flag Mode"] = 1
  debug.parameters["Trigger Mode"] = triggerMode
  debug.parameters["Trigger Value"] = 3
  deck.resize(debug, "Input", 2)
  debug.inputs[0].value = "RISING"
  debug.inputs[1].value = "FALLING"

let problems = deck.check()
if problems.len > 0:
  quit("test_deck.dck: " & problems.join("\n"))

createDir DeckDir
echo "wrote ", deck.toDck(DeckDir / "test_deck.dck")
