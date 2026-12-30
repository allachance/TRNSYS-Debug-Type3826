## Writes the proforma of Type3826 for TRNSYS 18 with TRNCode; `nimble dist` runs it with the folder to write in.
##
## The Type has its proforma beside it, in its group folder. It is written in the subfolder of its Studio category,
## with its icon from `assets`, where Studio looks.

import std/os

import ../vendor/trncode
import debug/proforma3826

const Assets = currentSourcePath().parentDir.parentDir / "assets"

let dir = paramStr(1) / "Utility (Addons)" / "Debug"
createDir dir
copyFileToDir(Assets / "Type3826.bmp", dir)
echo "wrote ", proforma3826.proforma.toXmltmf(dir / "Type3826.xmltmf")
