---
name: performance
description: Measure, limit and protect performance - exact request and save counts, growth checks, and the before/after table for a PR. Use for any change to start-up, a screen, the guide, a title page, playback start or a refresh, when a performance test fails, or when adding a limit.
---
# Performance

Background and rules: `docs/Performance.md`. `npm test` runs everything here; this skill is how to
work with it.

## Before you change anything
Run the checks on the untouched code and keep what they print. These are your "before" numbers:
```bash
npm run test:performance     # live TV, the guide, and how work grows
npm run test:media           # the same limits for media servers
```

## After
Run the same commands. Then:
- **A request or save count failed**: the message lists what should be asked and what was. Reuse,
  batch or move the extra ones off the path. Change the number only when the extra work is the point
  of the change, and say why in the pull request.
- **Growth failed**: four times the data took more than five times as long. Look for a loop inside a
  loop, a search through a list, or a regular expression made inside a loop. A near miss is timed
  again by the test itself, so a failure is seldom noise; run it alone to be sure.
- **"Too quick to measure"**: the job did nothing, or its list is too short. Fix the case.
- **Guidance failed** (`npm run check:guidance`): a doc, rule, skill or agent names something that
  moved. Fix the guidance.

## Adding protection for a new path
1. **Live TV, the guide, a playlist**: add a case to `tests/PerformanceLoads.test.brs`. Run the real
   Task function and give `costs` the exact requests and saves. Test two sizes when the work depends
   on the data, and a second open with nothing changed.
2. **Media servers**: add it to `budgetTests` in the server's library suite, which counts requests
   and how many waits one after another they cost.
3. **Work on a long list**: add a case to `tests/PerformanceGrowth.test.brs`. Build the list outside
   the job, keep each item small, and check the job's answer.
4. **Prove it**: break the code on purpose (ask twice, search a list in the loop), see the test fail,
   and put the code back.

## On a device
These tests cannot see frames, memory or start-up time on a Roku. `docs/NATIVE-DEVICE-WORKFLOW.md`
says how a device is used; `scripts/measure_roku_resources.py` and `scripts/check-roku-beacon-trace.mjs`
read what it reports. Never use someone's own Roku unless they say so.

## PR table
| Path | Before | After |
|---|---:|---:|
| case | number | number |

Say what was not measured, such as anything on a real Roku, rather than leaving it out.
