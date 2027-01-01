# Package

version       = "0.1.0"
author        = "Ghazali"
description   = "Nimony port of Rust's tinyvec crate: Safe vec-like data structures with inline storage"
license       = "Zlib OR Apache-2.0 OR MIT"
srcDir        = "src"

# Dependencies
# Compiler: Nimony 6.0.0 (commit a02d1c5c4). The `nim` bound is for Nimble itself.

requires "nim >= 2.0.0"

# Tasks

import std/strutils

proc pathFlags(): string =
  result = " -p:src"

task typecheck, "Type-check the library with Nimony":
  exec "nimony check" & pathFlags() & " src/tinyvec.nim"

task test, "Run test suite":
  exec "nimony c -r" & pathFlags() & " tests/test_tinyvec.nim"

task docs, "Generate HTML documentation":
  exec "nimony doc --outdir:docs" & pathFlags() & " src/tinyvec.nim"

task doctest, "Compile and run every nim block in README.md":
  mkDir "nimcache/readme"
  var inside = false
  var code = ""
  var n = 0
  for line in readFile("README.md").splitLines:
    let fence = line.strip(leading = false)
    if not inside and fence == "```nim":
      inside = true
      code = ""
    elif inside and fence == "```":
      inside = false
      inc n
      let file = "nimcache/readme/ex" & $n & ".nim"
      writeFile(file, code)
      exec "nimony c -r -f" & pathFlags() & " " & file
    elif inside:
      code.add line & "\n"
  echo "README examples passed: " & $n
