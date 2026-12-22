---
paths:
  - "components/**"
  - "source/**"
  - "scripts/test.mjs"
  - "tests/Performance*.test.brs"
---
# Performance

`docs/Performance.md` says how performance is held. `npm test` enforces it; these rules keep a
change from fighting it.

- Nothing gets slower. Fix the cause of a failed limit; never raise a number, loosen the growth
  limit or drop a case to make a change pass. An intended cost needs the number and the reason in
  the pull request.
- A path people wait on (start, opening a screen, the guide, a title, Play, a refresh) gets an exact
  limit on its requests and saves in the same change.
- Nothing is asked before there is a server or a sign-in. A second open reuses what the first read.
- Work grows with the data in pages, never a request per row; an unchanged refresh saves nothing.
- Network, files, `ParseJson` of a server's answer and long loops belong in a Task. The render thread
  only reads fields and updates nodes.
- In a loop: no `CreateObject("roRegex")`, no scan of another list (use an associative array), no
  `FormatJson`, no print.
- Rows and tiles are reused. Do not create nodes per item, or set a field that has not changed.
- Use the performance-reviewer agent on any diff touching a path above, and put the before and after
  table in the pull request.
