# XMLTV text decode: skip regex construction when there is no entity

## What changed

`xmltvDecodedText` (`source/XmltvModel.brs`) decodes `&...;` entities in a programme's title,
description and sub-title. For text containing no `&` it still built six `roRegex` objects (five
named-entity replacements and the unknown-entity check) and ran them, to return the input
unchanged. It now returns early when the text has no `&`. Output is identical by construction:
with no `&` the numeric-entity loop never runs, none of the five replacements has anything to
match, and the unknown-entity pattern cannot match.

Per programme the guide path decodes up to three fields, so a feed of N programmes built about
`18 * N` regexes before and builds them only for the few fields that contain an `&` now
(counted from the code, not measured on a device).

## Tests

`tests/XmltvModel.test.brs` pins the decoder's behaviour on both sides of the early return:
plain text, empty text, a lone `&`, named entities, numeric entities, an unknown entity and a
control-character entity. They also pass against the unmodified decoder, which is what shows the
change is behaviour-preserving.

## Benchmark

`node scripts/bench-regex.mjs [baseline-ref]` runs `tests/bench/RegexCache.bench.brs` against a
baseline git ref and the working tree on the `brs` interpreter and checks the outputs are
identical (it hashes them). **The interpreter is JavaScript, not a Roku: absolute times mean
nothing for the device and run-to-run noise is large** (the M3U row below moved 11.5 s -> 19.2 s
with identical code). Compare only interleaved repeats.

XMLTV text fields, 5,000 programmes, old and new interleaved, four runs:

| run | before ms | after ms |
|---:|---:|---:|
| 1 | 18,321 | 9,506 |
| 2 | 17,802 | 7,961 |
| 3 | 21,617 | 9,131 |
| 4 | 18,190 | 8,826 |
| median | 18,256 | 8,979 (about 50% less) |

Output hash identical in every run. A confirmation on a real Roku (the XMLTV window parse time in
the existing resource measurement workflow) is still worth doing.

## Measured and not shipped: a shared compiled-regex cache

Hoisting every per-call `CreateObject("roRegex", ...)` in `DispatcharrModel.brs`, `M3uModel.brs`
and `XmltvModel.brs` into one cached helper produced identical output but was **not faster on the
interpreter** (channel normalise 12.4 -> 16.6 s, M3U parse 34.3 -> 41.6 s), because the helper's
call, key join and lookup cost more than the interpreter's cheap `CreateObject`. Whether regex
compilation is expensive enough on Roku hardware to flip that is unknown, so it was left out.
If a device measurement shows regex construction is hot in `normalizeChannel` or the M3U parser,
revisit it then.
