## Runs decks in TRNSYS, which loads the installed Type3826: run `nimble deploy` first.
## `nimble test` writes the valid deck before each run, with `write_deck.nim`: git ignores it.
## The trnrun library downloads its own executables on first use.

import std/[os, strformat, strutils, times, unittest]

import trnrun

const
  TrnExe = "C:/TRNSYS18/Exe/TrnEXE64.exe"
  InstalledDll = "C:/TRNSYS18/UserLib/ReleaseDLLs/debug.dll"
  TestsDir = currentSourcePath().parentDir
  BuiltDll = TestsDir.parentDir / "build/dll/ReleaseDLLs/debug.dll"
  DllSources = ["src/types.nim", "src/debug/type3826.nim", "vendor/trnsys.nim"]
  ValidDeck = TestsDir / "dck" / "test_deck.dck"
  RunsDir = TestsDir.parentDir / "build" / "tests" ## For the decks that stop.

proc run(deckFile: string): Simulation =
  ## Runs a deck to its end; its outcome and fatals are shown if the calling test fails.
  let daemon = newDaemon(workers = 1)
  defer: daemon.close()
  let settings = SimulationSettings(
    trnexePath: some(TrnExe),
    watchTimeout: some(120_000),
    killOnTimeout: some(true))
  result = daemon.wait(daemon.add(deckFile, settings))

  checkpoint &"{deckFile}: {result.trnrunStatus} {result.trnrunMessage} {result.error}"
  for line in result.diagnostics:
    checkpoint line
  for log in result.logs:
    if log.severity == sevFatal:
      checkpoint &"Fatal from unit {log.unitId}, type {log.typeId}: {log.message} {log.information}"

proc writeDeck(name: string, flagMode, triggerMode: int, triggerValue: float): string =
  ## Writes a deck with one Type3826, as unit 2, whose inputs are `TIME` and -1, and returns its path.
  createDir RunsDir
  result = RunsDir / name & ".dck"
  writeFile result, &"""
VERSION 18
SIMULATION 0 4 1
EQUATIONS 2
X = TIME
Y = 0 - 1
UNIT 2 TYPE 3826 Debug
PARAMETERS 3
{flagMode} {triggerMode} {triggerValue}
INPUTS 2
X Y
0 0
END
"""

proc flags(sim: Simulation, severity: LogSeverity, unit: int): seq[(int, float)] =
  ## The number of the input and the time of each flag that a unit raised, in order.
  result = @[]
  for log in sim.logs:
    let information = log.information.get("")
    if log.severity == severity and log.unitId == some(unit) and "Debug flag triggered" in information:
      result.add (parseInt(information.split('#')[1].split(',')[0]), log.time)

template checkBadParameter(deckFile, problem: string) =
  ## Type3826 must report `problem` as the only fatal.
  ## A template, because a `check` failing inside a proc does not mark the test as failed.
  let sim = run(deckFile)
  check sim.succeeded == some(false)
  check sim.fatals == 1
  for log in sim.logs:
    if log.severity == sevFatal:
      check log.unitId == some(2)
      check log.typeId == some(3826)
      check problem in log.information.get("")

suite "TRNSYS deck":
  test "the installed Type3826 is up to date":
    checkpoint "Run `nimble deploy`: the other tests would run an old Type3826"
    require fileExists(BuiltDll) and fileExists(InstalledDll)
    for source in DllSources:
      checkpoint source
      check getLastModificationTime(TestsDir.parentDir / source) <= getLastModificationTime(BuiltDll)
    check sameFileContent(BuiltDll, InstalledDll)

  test "warning mode flags each input that meets the condition, at each timestep, and keeps running":
    # From the start time, input 1 is 0, 1, 2, 3 then 4, and input 2 is 4, 3, 2, 1 then 0. The trigger value is 3.
    # The start time is not checked: it would give (2, 0.0) for Greater and (1, 0.0) for Smaller.
    let sim = run(ValidDeck)
    check sim.succeeded == some(true)
    check sim.fatals == 0
    check sim.flags(sevWarning, unit = 2) == @[(2, 1.0), (1, 3.0)] # Equal
    check sim.flags(sevWarning, unit = 3) == @[(1, 4.0)] # Greater
    check sim.flags(sevWarning, unit = 4) == @[(1, 1.0), (1, 2.0), (2, 2.0), (2, 3.0), (2, 4.0)] # Smaller

  test "error mode stops the simulation at the first timestep that meets the condition":
    let sim = run(writeDeck("error", 2, 2, 1.5))
    check sim.succeeded == some(false)
    check sim.flags(sevFatal, unit = 2) == @[(1, 2.0)]

  test "rejects an unknown flag mode":
    checkBadParameter(writeDeck("bad_flag_mode", 3, 1, 0), "Flag mode must be 1 (warning) or 2 (error)")

  test "rejects an unknown trigger mode":
    checkBadParameter(writeDeck("bad_trigger_mode", 1, 4, 0), "Trigger mode must be 1 (equal), 2 (greater) or 3 (smaller)")
