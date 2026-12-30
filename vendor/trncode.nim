## Wraps TRNCode, a Python package. Its procs mirror TRNCode's own API; helpers belong in the programs that use them.
##
## Importing this module starts the Python of the project's uv environment (`pyproject.toml`), through nimpy.

import std/[json, options, os, osproc, sequtils, strutils]

import nimpy
import nimpy/py_lib

export options

type
  Role* = enum
    ## What a variable or cycle is.
    roleParameter = "parameter"
    roleInput = "input"
    roleOutput = "output"
    roleDerivative = "derivative"

  ValueType* = enum
    vtReal = "real"
    vtInteger = "integer"
    vtString = "string"
    vtBoolean = "boolean"

  ModelMode* = enum
    ## Studio's "Model" button.
    modeDetailed = "detailed"
    modeSimplified = "simplified"
    modeEmpirical = "empirical"
    modeConventional = "conventional"

  Validation* = enum
    ## How the Type was validated.
    valQualitative = "qualitative"
    valAnalytical = "analytical"
    valNumerical = "numerical"
    valExperimental = "experimental"
    valInAssembly = "in_assembly"

  Proforma* = object
    ## A TRNSYS Studio proforma: fill it in with `add`, `addCycle` and the like, then write it with `toXmltmf`.
    py: PyObject

  Cycle* = object
    ## Variables that Studio repeats; the default value stands for no cycle.
    py: PyObject

  Deck* = object
    ## A TRNSYS deck: fill it in with `addComponent`, then write it with `toDck`.
    py: PyObject

  Component* = object
    ## A component of a deck.
    py: PyObject

  Values* = object
    ## The parameters, inputs, outputs or external files of a component.
    ## All but the files also go by the names of the proforma, ignoring case.
    py: PyObject

  Value* = object
    ## One of the `Values`.
    py: PyObject

# ------------------------------------------------------------
# Python
# ------------------------------------------------------------
proc importTrncode(): PyObject =
  ## nimpy only looks for a Python on PATH, so this asks uv, which also creates or updates the environment.
  const Where = "import sys, sysconfig; print(sys.base_prefix); print(sysconfig.get_path('purelib')); " &
    "print('python%d%d.dll' % sys.version_info[:2])"
  # Without poStdErrToStdOut: uv reports what it installs on stderr.
  let (output, code) = execCmdEx(quoteShellCommand(["uv", "run", "python", "-c", Where]), {poUsePath},
    workingDir = currentSourcePath().parentDir.parentDir)
  let lines = output.strip().splitLines()
  if code != 0 or lines.len != 3:
    quit("Cannot find the project's Python: `uv run python` exited with code " & $code & "\n" & output)
  let (home, packages, dll) = (lines[0], lines[1], lines[2])
  putEnv("PYTHONHOME", home)
  pyInitLibPath(home / dll)
  discard pyImport("site").addsitedir(packages) # Also reads the .pth files of editable packages.
  return pyImport("trncode")

let package = importTrncode()

proc toPython(node: JsonNode): PyObject =
  ## Returns a JSON object as a Python dict, which can then hold Python objects too.
  return pyBuiltinsModule().dict(node)

proc callWith(function: PyObject, args: JsonNode, kwargs: PyObject): PyObject =
  ## Calls `function(*args, **kwargs)`, for keywords that nimpy rejects because Nim reserves them, such as `type`.
  let call = pyBuiltinsModule().eval("lambda function, args, kwargs: function(*args, **kwargs)", pyDict())
  return call.callObject(function, args, kwargs)

func number(value: float): JsonNode =
  ## Whole numbers are written without decimals, and infinite bounds as none.
  if value in [-Inf, Inf]: newJNull()
  elif abs(value) < 1e15 and value == float(int64(value)): %int64(value)
  else: %value

# ------------------------------------------------------------
# Proformas
# ------------------------------------------------------------
proc newProforma*(
    name: string,
    typeNumber: int,
    author = "", organization = "", editor = "",
    creationDate = "", modificationDate = "",
    mode: static string = "detailed",
    validation: static seq[string] = @[],
    keywords: openArray[string] = [],
    icon = "",
    maxInstance = 0,
    details = "", comment = "", plugin = "",
): Proforma =
  ## Dates are free text, such as `May 01, 2025`.
  ## `mode` is a `ModelMode` and `validation` holds `Validation`s, as text; unknown ones do not compile.
  const
    checkedMode = parseEnum[ModelMode](mode)
    checkedValidation = validation.mapIt($parseEnum[Validation](it))
  # Not `package.Proforma`, which Nim reads as a conversion to the type above.
  return Proforma(py: package.getAttr("Proforma").callWith(%*[], toPython(%*{
    "format_version": "4.0",
    "object": name,
    "type": typeNumber,
    "author": author,
    "organization": organization,
    "editor": editor,
    "creation_date": creationDate,
    "modification_date": modificationDate,
    "mode": checkedMode,
    "validation": checkedValidation,
    "keywords": keywords,
    "icon": icon,
    "max_instance": maxInstance,
    "details": details,
    "comment": comment,
    "plugin": plugin,
  })))

proc add*(
    self: Proforma,
    role: static string,
    name: string,
    valueType: static string = "real",
    min = -Inf,
    max = Inf,
    minInclusive = true, maxInclusive = true,
    default: int | float | string = 0,
    dimension = "Dimensionless",
    unit = "-",
    symbol = "SN",
    definition = "",
    inside = Cycle(),
) =
  ## Adds a variable after the others of its role, or of the cycle `inside`.
  ##
  ## An infinite `min` or `max` is no bound. `default` can be text, such as `STEP`.
  ## `dimension` and `unit` are Studio's names, such as `Flow Rate` and `kg/hr`.
  ## `role` is a `Role` and `valueType` a `ValueType`, as text; unknown ones do not compile.
  const
    checkedRole = parseEnum[Role](role)
    checkedType = parseEnum[ValueType](valueType)
  let kwargs = toPython(%*{
    "type": checkedType,
    "min": number(min),
    "max": number(max),
    "min_inclusive": minInclusive,
    "max_inclusive": maxInclusive,
    "default": (when default is string: %default else: number(float(default))),
    "dimension": dimension,
    "unit": unit,
    "symbol": symbol,
    "definition": definition,
  })
  if not inside.py.isNil:
    kwargs["inside"] = inside.py
  discard self.py.getAttr("add").callWith(%*[checkedRole, name], kwargs)

proc addCycle*(
    self: Proforma,
    role: static string,
    variables: openArray[string],
    parameter = "", question = "",
    min = none(int), max = none(int),
    inside = Cycle(),
): Cycle {.discardable.} =
  ## Repeats consecutive variables, already added, as often as `parameter` or Studio's `question` says.
  ##
  ## Without `min` or `max`, the bounds are those of `parameter`, else 1 and 1000. `inside` nests the cycle in another.
  const checkedRole = parseEnum[Role](role)
  let kwargs = toPython(%*{"parameter": parameter, "question": question, "min": min, "max": max})
  if not inside.py.isNil:
    kwargs["inside"] = inside.py
  return Cycle(py: self.py.getAttr("add_cycle").callWith(%*[checkedRole, variables], kwargs))

proc addExternalFile*(
    self: Proforma, question: string, answer = "", answers: openArray[string] = [], parameter = "", designate = false
) =
  ## Adds a file that Studio asks for: `answer` is its default path, and `parameter` holds its logical unit.
  let file = self.py.add_external_file(question, answer = answer, parameter = parameter)
  file.answers = @answers
  file.designate = designate

proc addSpecialCard*(self: Proforma, name, question: string, answer = "", answers: openArray[string] = []) =
  ## Adds a special card that Studio asks for, such as `LABELS`.
  discard self.py.special_cards.append(pyImport("trncode.tmf").SpecialCard(
    name = name, question = question, answer = answer, answers = @answers))

proc toXmltmf*(self: Proforma, path: string): string {.discardable.} =
  ## Writes the `.xmltmf` file that Studio imports, and returns its path.
  return $self.py.to_xmltmf(path)

# ------------------------------------------------------------
# Decks
# ------------------------------------------------------------
proc newDeck*(description: string): Deck =
  ## Returns an empty deck, with `description` as its header.
  return Deck(py: package.getAttr("Deck").callObject(description))

proc addControlCards*(self: Deck) =
  ## Adds the control cards of a new Studio project, with `START`, `STOP` and `STEP` as variables.
  discard self.py.add_control_cards()

proc setItem(target: PyObject, key, value: JsonNode) =
  # Generic procs compile in the calling module, where nimpy's `[]=` is not imported: hence this proc.
  target[key] = value

proc `[]=`*(self: Deck, name: string, value: int | float | string) =
  ## Sets a constant or equation variable, such as `STOP`.
  setItem(self.py, %name, %value)

proc addEquations*(self: Deck, name: string, equations: openArray[(string, string)]) =
  ## Adds a block of equations, each a name and its formula, such as `("Angle", "15 * TIME")`.
  let values = newJObject()
  for (variable, formula) in equations:
    values[variable] = %formula
  discard self.py.add_equations(name, values)

proc addComponent*(self: Deck, proforma: string, name = ""): Component =
  ## Adds a component with its default values, from a proforma installed in Studio, such as `Type25c`.
  return Component(py: self.py.add_component(proforma, name = name))

proc resize*(self: Deck, component: Component, name: string, count: int) =
  ## Repeats the cycle of `name` `count` times: its variables are then named `name-1`, `name-2`...
  discard self.py.resize(component.py, name, count)

proc check*(self: Deck): seq[string] =
  ## Returns the problems that TRNSYS would report, and values out of their proforma bounds: one line each.
  result = @[]
  for problem in package.getAttr("check").callObject(self.py):
    result.add $problem

proc toDck*(self: Deck, path: string): string {.discardable.} =
  ## Writes the `.dck` file and returns its path.
  return $self.py.to_dck(path)

# ------------------------------------------------------------
# Components
# ------------------------------------------------------------
proc parameters*(self: Component): Values =
  return Values(py: self.py.parameters)

proc inputs*(self: Component): Values =
  return Values(py: self.py.inputs)

proc outputs*(self: Component): Values =
  return Values(py: self.py.outputs)

proc externalFiles*(self: Component): Values =
  ## The paths of the external files, by position; `***` in a path is the name of the deck.
  return Values(py: self.py.external_files)

iterator items*(self: Values): string =
  ## Yields the names, in order.
  for name in self.py:
    yield $name

proc getItem(self: Values, key: JsonNode): Value =
  return Value(py: self.py[key])

proc `[]`*(self: Values, key: int | string): Value =
  ## Returns a value by its position from 0, or by its name.
  return self.getItem(%key)

proc `[]=`*(self: Values, key: int | string, value: int | float | string) =
  setItem(self.py, %key, %value)

proc connectItem(self: Values, key: JsonNode, output: Value) =
  self.py[key] = output.py

proc `[]=`*(self: Values, key: int | string, output: Value) =
  ## Wires an input to an output of another component.
  self.connectItem(%key, output)

proc `value=`*(self: Value, name: string) =
  ## Connects an input to an equation, or to `TIME`, by its name.
  self.py.value = name

proc `initialValue=`*(self: Value, value: string) =
  ## Sets the initial value of a connected input, which is the column label for a printer.
  self.py.initial_value = value
