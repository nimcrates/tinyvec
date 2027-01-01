## tinyvec — a port of the Rust `tinyvec` crate (TinyVec) to Nimony.
##
## A vector that starts inline (a fixed array of N) and spills to a heap seq
## when it grows past N: a variant object (`case isInline`) mirroring the
## crate's `TinyVec::Inline(ArrayVec)/Heap(Vec)` enum, with the same
## "spill on push past N" and "shrink back to inline" semantics.
##
## Nim adaptations:
## - `pop` returns `Opt[T]` instead of `Option`.
## - `drain`/`splice`/`IntoIter` are not ported; `items`, `toSeq`,
##  `resize`, `splitOff`-free core is.
## - `capacity` for the heap case reports the seq length (Nimony seqs do
##   not expose their allocation capacity).

import std/[assertions, opt]

type
  TinyVec*[N: static int; T] = object
    ## Inline-or-heap vector. Only `0 ..< len` elements are valid.
    case isInline*: bool
    of true:
      inlineData*: array[N, T]
      inlineLen*: int
    of false:
      heap*: seq[T]

proc initTinyVec*[N: static int; T: HasDefault](): TinyVec[N, T] =
  ## New, empty, inline vec.
  result = TinyVec[N, T](isInline: true, inlineLen: 0)

proc initTinyVecFromArray*[N: static int; T](a: array[N, T]): TinyVec[N, T] =
  ## Wrap a full array (the crate's `From<[T; N]>`).
  result = TinyVec[N, T](isInline: true, inlineData: a, inlineLen: N)

proc isInline*[N: static int; T](v: TinyVec[N, T]): bool = v.isInline
proc isHeap*[N: static int; T](v: TinyVec[N, T]): bool = not v.isInline

proc len*[N: static int; T](v: TinyVec[N, T]): int =
  case v.isInline
  of true: v.inlineLen
  of false: v.heap.len

proc isEmpty*[N: static int; T](v: TinyVec[N, T]): bool = v.len == 0

proc capacity*[N: static int; T](v: TinyVec[N, T]): int =
  ## Inline capacity is N; heap capacity is approximated by the seq length.
  case v.isInline
  of true: N
  of false: v.heap.len

proc push*[N: static int; T](v: var TinyVec[N, T]; val: sink T) =
  ## Append, spilling to the heap when the inline array is full.
  case v.isInline
  of true:
    if v.inlineLen < N:
      v.inlineData[v.inlineLen] = val
      inc v.inlineLen
    else:
      # spill: move inline contents to a heap seq, then push
      var h = newSeq[T]()
      for i in 0 ..< v.inlineLen:
        h.add v.inlineData[i]
      h.add val
      v = TinyVec[N, T](isInline: false, heap: h)
  of false:
    v.heap.add val

proc pop*[N: static int; T](v: var TinyVec[N, T]): Opt[T] =
  case v.isInline
  of true:
    if v.inlineLen > 0:
      dec v.inlineLen
      result = some(v.inlineData[v.inlineLen])
    else:
      result = none[T]()
  of false:
    if v.heap.len > 0:
      result = some(v.heap.pop())
    else:
      result = none[T]()

proc `[]`*[N: static int; T](v: TinyVec[N, T]; i: int): T =
  assert i < v.len
  case v.isInline
  of true: v.inlineData[i]
  of false: v.heap[i]

proc `[]=`*[N: static int; T](v: var TinyVec[N, T]; i: int; x: sink T) =
  assert i < v.len
  case v.isInline
  of true: v.inlineData[i] = x
  of false: v.heap[i] = x

proc clear*[N: static int; T: HasDefault](v: var TinyVec[N, T]) =
  case v.isInline
  of true: v.inlineLen = 0
  of false: v.heap.setLen(0)

proc toSeq*[N: static int; T](v: TinyVec[N, T]): seq[T] =
  ## Copy the elements out (the crate's `as_slice` gives a view).
  result = newSeq[T]()
  case v.isInline
  of true:
    for i in 0 ..< v.inlineLen:
      result.add v.inlineData[i]
  of false:
    for x in v.heap.items:
      result.add x

proc asSlice*[N: static int; T](v: TinyVec[N, T]): seq[T] =
  v.toSeq()

iterator items*[N: static int; T](v: TinyVec[N, T]): T =
  case v.isInline
  of true:
    for i in 0 ..< v.inlineLen:
      yield v.inlineData[i]
  of false:
    for x in v.heap.items:
      yield x

proc moveToTheHeap*[N: static int; T](v: var TinyVec[N, T]) =
  ## If inline, move the contents to the heap.
  case v.isInline
  of true:
    var h = newSeq[T]()
    for i in 0 ..< v.inlineLen:
      h.add v.inlineData[i]
    v = TinyVec[N, T](isInline: false, heap: h)
  of false:
    discard

proc shrinkToFit*[N: static int; T: HasDefault](v: var TinyVec[N, T]) =
  ## If on the heap and short enough, move back inline.
  case v.isInline
  of true:
    discard
  of false:
    if v.heap.len <= N:
      let n = v.heap.len
      var a = default(array[N, T])
      for i in 0 ..< n:
        a[i] = v.heap[i]
      v = TinyVec[N, T](isInline: true, inlineData: a, inlineLen: n)

proc swapRemove*[N: static int; T](v: var TinyVec[N, T]; index: int): T =
  ## Remove at `index`, swapping the last element into the hole.
  assert index < v.len
  let last = v.len - 1
  result = v[index]
  v[index] = v[last]
  discard v.pop()

proc resize*[N: static int; T: HasDefault](v: var TinyVec[N, T]; newLen: int; val: T) =
  ## Truncate or extend (extending fills with copies of `val`).
  case v.isInline
  of true:
    if newLen <= v.inlineLen:
      v.inlineLen = newLen
    elif newLen <= N:
      for i in v.inlineLen ..< newLen:
        v.inlineData[i] = val
      v.inlineLen = newLen
    else:
      var h = newSeq[T]()
      for i in 0 ..< v.inlineLen:
        h.add v.inlineData[i]
      for i in v.inlineLen ..< newLen:
        h.add val
      v = TinyVec[N, T](isInline: false, heap: h)
  of false:
    if newLen <= v.heap.len:
      v.heap.setLen(newLen)
    else:
      while v.heap.len < newLen:
        v.heap.add val

proc `==`*[N: static int; T: Equatable](a, b: TinyVec[N, T]): bool =
  if a.len != b.len:
    return false
  for i in 0 ..< a.len:
    if a[i] != b[i]:
      return false
  result = true
