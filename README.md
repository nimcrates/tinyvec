# tinyvec — TinyVec for Nimony

![CI](https://github.com/NimCrates/tinyvec/actions/workflows/ci.yml/badge.svg)

A **Nimony** port of the Rust [`tinyvec`](https://crates.io/crates/tinyvec) crate. Built for **Nimony 6.0.0**
(commit `a02d1c5c4`, 2026-12-29). See [status.md](status.md) for what is ported and how it differs.

## Installation

```sh
nimble install https://github.com/NimCrates/tinyvec
# or, inside an Atlas workspace
atlas use https://github.com/NimCrates/tinyvec
```

Then add the package to Nimony's search path: `nimony c -p:"$(nimble path tinyvec)" app.nim`
(repeat `-p:` for each dependency).

## Dependencies

None.

## Development

```sh
nimble typecheck   # nimony check
nimble test        # test suite
nimble doctest     # run the examples below
nimble docs        # HTML docs in docs/
```

A port of the Rust `tinyvec` crate's `TinyVec`: a vector that starts out
inline (a fixed array of `N` plus a length — zero allocation) and spills to
a heap `seq` when it grows past `N`, exactly like the crate's
`Inline(ArrayVec)/Heap(Vec)` enum. `shrinkToFit` walks it back inline once
the length fits; popping back under `N` does *not* (as in the crate).

## Import

Each example imports what it needs — typically `import std/[syncio, assertions, opt]`
for `echo`/`assert` plus the `Opt` results, and `import tinyvec`. Every ```nim block
in this file is a complete, runnable program; `nimble doctest` compiles
and runs them all.

## API

| Symbol | Kind | Description |
|---|---|---|
| `TinyVec[N, T]` | object | Inline-or-heap vector (variant on `isInline`) |
| `initTinyVec[N, T](): TinyVec[N, T]` | proc | New, empty, inline vector |
| `initTinyVecFromArray[N, T](a: array[N, T]): TinyVec[N, T]` | proc | Wrap a full array inline |
| `isInline(v)` / `isHeap(v)` | proc | Which representation is live? |
| `len` / `isEmpty` / `capacity` | proc | `N` inline; the seq length once spilled |
| `push(v, val)` | proc | Append, spilling to the heap past `N` |
| `pop(v): Opt[T]` | proc | Remove and return the last element |
| `v[i]` / `v[i] = x` | proc | Element access in either representation |
| `clear(v)` | proc | Empty the vector |
| `toSeq(v): seq[T]` / `asSlice(v): seq[T]` | proc | Copy the elements out |
| `items` | iterator | Iterate the elements |
| `moveToTheHeap(v)` | proc | Force the heap representation |
| `shrinkToFit(v)` | proc | Move back inline when the length fits `N` |
| `swapRemove(v, index): T` | proc | Remove in O(1): the last element fills the hole |
| `resize(v, newLen, val)` | proc | Truncate, or extend filling with copies of `val` |
| `==` | proc | Content equality across representations |

## Example 1 — an inline vector with seq ergonomics

```nim
import std/[syncio, assertions, opt]
import tinyvec

# A TinyVec[3, int] holds three elements inline - no allocation:
var v: TinyVec[3, int] = initTinyVec()
assert v.isInline
assert v.capacity == 3
assert v.isEmpty

v.push(1)
v.push(2)
v.push(3)
assert v.isInline
assert v.len == 3
assert v.toSeq == @[1, 2, 3]

# Element access works the same in either representation:
assert v[0] == 1
v[0] = 10
assert v[0] == 10

# pop returns the last element:
assert v.pop().get(0) == 3
assert v.toSeq == @[10, 2]

# initTinyVecFromArray wraps a full array inline:
let w = initTinyVecFromArray([9, 8, 7, 6, 5, 4, 3, 2, 1])
assert w.len == 9
assert w.isInline
assert w.toSeq == @[9, 8, 7, 6, 5, 4, 3, 2, 1]
echo "basic example OK"
```

## Example 2 — spilling, shrinking, moving

```nim
import std/[syncio, assertions, opt]
import tinyvec

var v: TinyVec[3, int] = initTinyVec()
v.push(1)
v.push(2)
v.push(3)
assert v.isInline

v.push(4) # past N: spills to the heap
assert v.isHeap
assert v.toSeq == @[1, 2, 3, 4]
assert v.len == 4

# Popping back below N does NOT shrink automatically (as in the crate):
discard v.pop()
assert v.isHeap
assert v.toSeq == @[1, 2, 3]

# shrinkToFit moves it back inline once the length fits N again:
v.shrinkToFit()
assert v.isInline
assert v.toSeq == @[1, 2, 3]

# moveToTheHeap forces the heap representation at will:
var h: TinyVec[4, int] = initTinyVec()
h.moveToTheHeap()
assert h.isHeap
assert h.len == 0
h.push(1)
h.shrinkToFit()
assert h.isInline
assert h.capacity == 4

# and back out again - the data follows the representation:
h.moveToTheHeap()
h.push(2)
h.push(3)
h.push(4)
assert h.len == 4
assert h.toSeq == @[1, 2, 3, 4]
echo "spill example OK"
```

## Example 3 — swapRemove, resize, equality, clear

```nim
import std/[syncio, assertions, opt]
import tinyvec

# swapRemove removes at an index, moving the last element into the hole:
var v: TinyVec[10, int] = initTinyVec()
v.push(1)
v.push(2)
v.push(3)
v.push(4)
assert v.swapRemove(3) == 4
assert v.toSeq == @[1, 2, 3]
assert v.swapRemove(0) == 1
assert v.toSeq == @[3, 2]

# resize truncates, or extends by filling with copies of a value:
var r: TinyVec[10, int] = initTinyVec()
r.resize(20, 5)
assert r.len == 20
assert r.isHeap # 20 does not fit 10 inline slots
var allFive = true
for x in r.items:
  if x != 5:
    allFive = false
assert allFive

# == compares contents, not representation (inline == heap):
var a: TinyVec[2, int] = initTinyVec()
var b: TinyVec[2, int] = initTinyVec()
a.push(1)
a.push(2)
b.moveToTheHeap()
b.push(1)
b.push(2)
assert a == b
b.push(3)
assert not (a == b)

# clear empties the vector without changing its representation:
var c: TinyVec[3, string] = initTinyVec()
c.push("a")
c.push("b")
c.push("c")
c.push("d")
assert c.isHeap
c.clear()
assert c.isEmpty
c.push("x")
assert c.toSeq == @["x"]
echo "operations example OK"
```

## Notes

- `pop` returns `Opt[T]`; `capacity` on the heap side reports the seq
  length, since Nimony seqs do not expose their allocation capacity.
- `drain`, `splice`, `reserve`, `IntoIter` and serde are not ported.
- See [status.md](status.md) for the full deviation list.

## Credits and license

Ported from [`tinyvec`](https://crates.io/crates/tinyvec); credit for the design belongs to its authors. The Nim port is by Ghazali.
License: `Zlib OR Apache-2.0 OR MIT`. See [LICENSE](LICENSE).
