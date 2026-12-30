import std/strutils

# Package
version = "0.2.0"
author = "Alex Lachance"
description = "Raises a TRNSYS warning or error when an input meets a trigger condition"
license = "MIT"
srcDir = "src"

# Dependencies
requires "nim >= 2.2.12"
# nimpy is for the scripts that call TRNCode, a Python package.
taskRequires "test", "nimpy >= 0.2.1", "https://github.com/NRCan/TRNRun?subdir=libraries/nim >= 0.11.1"
taskRequires "dist", "nimpy >= 0.2.1"
taskRequires "deploy", "nimpy >= 0.2.1"
taskRequires "example", "nimpy >= 0.2.1", "https://github.com/NRCan/TRNRun?subdir=libraries/nim >= 0.11.1"

# Config
type
  Mode = object
    name: string
    flags: seq[string]
    dirPrefix: string

const
  mainFile = "types.nim"
  dllFile = "debug.dll"
  dllDir = "build/dll"
  cacheDir = "build/nimcache"
  scriptDir = "build/scripts"
  distDir = "dist"
  proformaDir = "build/proformas"
  zigcc = "scripts/zigcc.bat"
  target = "x86_64-windows-gnu"
  trnLib = "C:/TRNSYS18/Exe/TRNDll64.lib"

  releaseMode = Mode(name: "release", flags: @["-d:release", "--opt:speed"], dirPrefix: "ReleaseDLLs")
  debugMode = Mode(name: "debug", flags: @["-d:debug", "--linedir:on"], dirPrefix: "DebugDLLs")

# Build
proc compileDll(mode: Mode) =
  let dir = dllDir & "/" & mode.dirPrefix

  if not fileExists(zigcc):
    quit("Missing zig cc wrapper: " & zigcc)
  if not fileExists(trnLib):
    quit("Missing TRNSYS import library: " & trnLib)

  mkDir dir

  var args: seq[string]
  args.add "nim c"
  args.add "--app:lib"
  args.add "--os:windows"
  args.add "--cpu:amd64"
  args.add "--cc:clang"
  args.add "--clang.exe:" & zigcc
  args.add "--clang.linkerexe:" & zigcc
  args.add "--passC:--target=" & target
  args.add "--passL:--target=" & target
  args.add "--passC:-ffp-exception-behavior=strict" # TRNSYS traps bad calculations: never do one ahead of its check.
  args.add "--passL:" & trnLib
  args.add "--nimcache:" & cacheDir & "/" & mode.name
  args.add "--out:" & dir & "/" & dllFile
  args.add mode.flags
  args.add srcDir & "/" & mainFile

  exec args.join(" ")

proc compileAllDlls() =
  if dirExists(dllDir):
    rmDir dllDir

  compileDll(releaseMode)
  compileDll(debugMode)

proc runScript(file: string, packages: seq[string], args = "") =
  ## Runs a Nim script with its `packages`; Nimble does not pass those of `taskRequires` to `nim`.
  var paths = ""
  for package in packages:
    let (output, code) = gorgeEx("nimble path " & package)
    if code != 0:
      quit("Cannot find " & package & ": " & output)
    # One line per installed copy, newest version first.
    paths.add " --path:\"" & output.strip().splitLines()[0] & "\""
  exec "nim c -r --hints:off" & paths & " --nimcache:" & cacheDir & "/scripts --outdir:" & scriptDir & " " & file &
    " " & args

proc buildPackage() =
  if "version = \"" & version & "\"" notin readFile("trn.toml"):
    quit("trn.toml version must match debug.nimble: " & version)
  if dirExists(distDir):
    rmDir distDir
  if dirExists(proformaDir):
    rmDir proformaDir

  # trn mirrors this folder into Studio/Proformas, where subfolders are the categories.
  runScript("src/proformas.nim", @["nimpy"], proformaDir)

  exec "trn build"

# Tasks
task bin, "Build all DLLs":
  compileAllDlls()

task dist, "Build all DLLs and the trn package":
  compileAllDlls()
  buildPackage()

task deploy, "Build the trn package and install it":
  compileAllDlls()
  buildPackage()
  exec "trn install " & distDir & "/debug-" & version & "-x64.trnpkg"

task example, "Write the example deck, from the installed proforma, and run it":
  runScript("examples/debug.nim", @["nimpy", "trnrun"])

# Git ignores the test deck: write it before each run.
before test:
  runScript("tests/write_deck.nim", @["nimpy"])

task release64, "Build the 64-bit release DLL":
  compileDll(releaseMode)

task debug64, "Build the 64-bit debug DLL":
  compileDll(debugMode)
