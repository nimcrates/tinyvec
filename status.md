# tinyvec

> Compiler: Nimony 6.0.0 (commit `a02d1c5c4`, 2026-12-29). Usage and API: [README.md](README.md).

Port of the Rust `tinyvec` crate's `TinyVec` to Nimony: an inline-or-heap
vector. A variant object (`case isInline`) holds either an inline array of N
plus length, or a heap `seq` — mirroring the crate's
`TinyVec::Inline(ArrayVec)/Heap(Vec)` enum with its spill-on-push and
shrink-back-inline semantics.

Ported: `initTinyVec`, `initTinyVecFromArray`, `push` (spills past N),
`pop`, `[]`/`[]=`, `len`/`isEmpty`/`capacity`, `isInline`/`isHeap`,
`clear`, `toSeq`/`asSlice`, `items`, `moveToTheHeap`, `shrinkToFit`
(back to inline when short enough), `swapRemove`, `resize`, `==`. Tests are
the crate's tests/tinyvec.rs deterministic vectors (swap_remove,
move_to_heap_and_shrink, resize, from_array, spill behavior).

Deviations: `pop` returns `Opt`; `capacity` for the heap case reports the
seq length (Nimony seqs don't expose allocation capacity); `drain`,
`splice`, `reserve`, `IntoIter` and serde are not ported.
