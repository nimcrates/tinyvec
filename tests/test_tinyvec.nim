## Tests for tinyvec, ported from the crate's tests/tinyvec.rs
## (deterministic vectors).
import std/[syncio, assertions, opt]
import tinyvec

proc main =
  # TinyVec_swap_remove
  block:
    var v: TinyVec[10, int] = initTinyVec()
    v.push(1); v.push(2); v.push(3); v.push(4)
    assert v.swapRemove(3) == 4
    assert v.toSeq == @[1, 2, 3]
    assert v.swapRemove(0) == 1
    assert v.toSeq == @[3, 2]
    assert v.swapRemove(0) == 3
    assert v.toSeq == @[2]
    assert v.swapRemove(0) == 2
    assert v.toSeq == @[]
    assert v.isEmpty

  # spill on push past N
  block:
    var v: TinyVec[3, int] = initTinyVec()
    assert v.isInline
    assert v.capacity == 3
    v.push(1); v.push(2); v.push(3)
    assert v.isInline
    assert v.toSeq == @[1, 2, 3]
    v.push(4)  # spills
    assert v.isHeap
    assert v.toSeq == @[1, 2, 3, 4]
    assert v.len == 4
    # pop back to inline is NOT automatic (as in the crate)
    discard v.pop()
    assert v.isHeap
    assert v.toSeq == @[1, 2, 3]

  # TinyVec_move_to_heap_and_shrink
  block:
    var v: TinyVec[4, int] = initTinyVec()
    assert v.isInline
    v.moveToTheHeap()
    assert v.isHeap
    assert v.len == 0
    v.push(1)
    v.shrinkToFit()
    assert v.isInline
    assert v.capacity == 4
    v.moveToTheHeap()
    assert v.isHeap
    v.push(2); v.push(3); v.push(4)
    assert v.len == 4
    assert v.toSeq == @[1, 2, 3, 4]

  # shrink_to_fit moves back inline (crate doc example)
  block:
    var v: TinyVec[2, int] = initTinyVec()
    v.push(1); v.push(2); v.push(3)
    assert v.isHeap
    discard v.pop()
    assert v.isHeap
    v.shrinkToFit()
    assert v.isInline
    assert v.toSeq == @[1, 2]

  # TinyVec_resize
  block:
    var v: TinyVec[10, int] = initTinyVec()
    v.resize(20, 5)
    assert v.len == 20
    assert v.isHeap
    var allFive = true
    for x in v.items:
      if x != 5: allFive = false
    assert allFive

  # TinyVec_from_array
  block:
    let v = initTinyVecFromArray([9, 8, 7, 6, 5, 4, 3, 2, 1])
    assert v.len == 9
    assert v.isInline
    assert v.toSeq == @[9, 8, 7, 6, 5, 4, 3, 2, 1]

  # [] / []= mutation inline and heap
  block:
    var v: TinyVec[2, int] = initTinyVec()
    v.push(1); v.push(2)
    v[0] = 10
    assert v[0] == 10
    v.push(3)  # spill
    v[2] = 30
    assert v[2] == 30
    assert v.toSeq == @[10, 2, 30]

  # pop order across the spill boundary
  block:
    var v: TinyVec[1, int] = initTinyVec()
    v.push(1); v.push(2); v.push(3)
    assert v.pop().get(0) == 3
    assert v.pop().get(0) == 2
    assert v.pop().get(0) == 1
    assert v.pop().isNone

  # equality between representations
  block:
    var a: TinyVec[2, int] = initTinyVec()
    var b: TinyVec[2, int] = initTinyVec()
    a.push(1); a.push(2)
    b.moveToTheHeap()
    b.push(1); b.push(2)
    assert a == b
    b.push(3)
    assert not (a == b)

  # clear
  block:
    var v: TinyVec[3, string] = initTinyVec()
    v.push("a"); v.push("b"); v.push("c"); v.push("d")
    assert v.isHeap
    v.clear()
    assert v.isEmpty
    assert v.len == 0
    v.push("x")
    assert v.toSeq == @["x"]

  # inline data survives many pushes/pops (churn)
  block:
    var v: TinyVec[8, int] = initTinyVec()
    for i in 0 ..< 100:
      v.push(i)
    assert v.isHeap
    assert v.len == 100
    assert v[99] == 99

  echo "tinyvec: all tests passed"

main()
