# Performance

AerioTV must feel instant on a low-end Roku, and it must not get slower over time. Nothing here
relies on someone remembering to measure: the first three layers run in `npm test`, and a regression
fails it.

Read this before changing anything on a path people wait on: app start, opening a screen, scrolling
a grid or the guide, opening a title, pressing Play, a playlist or library refresh.

## 1. The layers

| Layer | What it catches | Runs | Same on any machine |
|---|---|---|---|
| Live TV limits | More requests or saves to open a playlist or a guide window | `npm test` | Yes |
| Media server limits | More requests, or more waits one after another, for a screen | `npm test` | Yes |
| Growth checks | Work that grows faster than the data | `npm test` | Yes, within its limit |
| Guidance check | Docs, rules, skills or agents that no longer match the code | `npm run test:media` | Yes |
| Device measurements | Start-up, memory, frames | By hand | No |

Prefer an exact count over a timing whenever a count can express the rule: it gives the same answer
everywhere.

## 2. Limits

A limit is an exact list of requests, and a number of saves, asserted in a test. The real Task code
runs over canned answers.

`tests/PerformanceLoads.test.brs` holds these:

| Path | Requests | Saves |
|---|---:|---:|
| Dispatcharr, first open | 3 | 1 |
| Dispatcharr, opened again with nothing changed | 3 | 0 |
| Dispatcharr, each further page of the channel list | +1 | |
| Dispatcharr, with a channel profile | +1 | |
| Xtream, any number of channels | 5 | |
| One guide window, any number of programmes | 1 | 1 |
| A guide window read a moment ago | 0 | 0 |

Media servers (For You, Library, a title page, a second open, one server and several) are held by
`budgetTests` in `tests/MediaServerEmbyLibrary.test.brs` and the Jellyfin and mixed suites, which also
count waits: requests sent together are one wait.

Rules every feature keeps:

- Nothing is asked before there is a server or a sign-in.
- A screen opened twice reads what the first open already has.
- Work grows with the data in pages, never per row.
- An unchanged refresh saves nothing.

When a limit must change, change the number in the same pull request and say why.

## 3. Growth checks

`tests/PerformanceGrowth.test.brs` times a job on a list, then on one four times as long, a moment
apart on the same machine. Four times the data takes about four times as long; a loop inside a loop
takes sixteen. More than five fails, so no stored times are needed and a slow machine changes nothing.
A near miss is timed again, and a job too quick to measure fails instead of passing.

It covers reading an M3U and an XMLTV guide, Dispatcharr's channels, matching channels to the guide,
and filtering to a group.

What it cannot see: code that is slower by the same amount for every item, and a very cheap search
hidden in slow work. Reading an M3U line is slow in the test interpreter, so a bare comparison
against every earlier channel lands right at the limit there. Reviewers still read the loops.

The interpreter is not a Roku. Its times mean nothing on their own; only the ratio does.

## 4. On a device

Frames, memory and start-up need a real Roku. `docs/NATIVE-DEVICE-WORKFLOW.md` says how one is used,
and `docs/RESOURCE-MEASUREMENTS-0.3.80.md` holds an earlier set of measurements. A pull request that
was not tried on a device says so.

## 5. Running

```bash
npm run test:performance     # live TV limits and growth, about a minute
npm run test:media           # media server limits and the guidance check
```

## 6. When you add or change a path people wait on

1. Add or extend its limit.
2. If it works through a long list, add a growth case.
3. Break the code on purpose once, to see the test fail.
4. Run the performance-reviewer agent, and put before and after numbers in the pull request.
