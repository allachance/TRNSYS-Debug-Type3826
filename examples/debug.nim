## Writes `debug.dck`, the example deck, with TRNCode, then runs it in TRNSYS with TRNRun: `nimble example`.
##
## Run it after `nimble deploy`, and commit the deck: both use the Type3826 installed in TRNSYS.
## The warnings are in `debug.log`, beside the deck.

import std/[os, strutils]

import trnrun

import ../vendor/trncode

let deck = newDeck("Type3826 example: warns when a room is over 25 degrees")
deck.addControlCards()
deck["START"] = 0
deck["STOP"] = 24
deck["STEP"] = 1

# A daily wave between 18 and 26, highest at 15:00.
deck.addEquations("Room", {"Temperature": "22 + 4 * SIN(15 * (TIME - 9))"})

let debug = deck.addComponent("Type3826", name = "Debug")
debug.parameters["Flag Mode"] = 1
debug.parameters["Trigger Mode"] = 2
debug.parameters["Trigger Value"] = 25
debug.inputs[0].value = "Temperature"

let problems = deck.check()
if problems.len > 0:
  quit("debug.dck: " & problems.join("\n"))

let deckFile = deck.toDck(currentSourcePath().parentDir / "debug.dck")
echo "wrote ", deckFile

let manager = newSimulationManager(workers = 1, stopOnError = true)
discard manager.add(deckFile)
manager.wait()
manager.close()
