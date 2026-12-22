---
name: media-server-mocks
description: Write, register, run or repair media server tests in the Roku repo without a real server or a Roku - the BrightScript harness, fake network, registry and nodes, fixtures of real answers, the sixteen homes, the case files shared with Android and Apple, the coverage gate and the lint. Use when adding or changing anything under source/MediaServer*, components/MediaServer* or components/MediaHub*, or when npm run test:media fails.
---
# Media server tests and mocks

Nobody is expected to own a server or a Roku. The mocks are the quality bar, so they must answer exactly as
the real server does.

## How a suite runs
`scripts/test.mjs` starts the `brs` interpreter once for each suite with a list of files: the shared pure
files, the suite's own component files, the fakes, the fixtures, then `tests/<suite>.test.brs`. No SceneGraph:
`m` is a plain object, `m.top` is whatever the test sets, and a node is an associative array.

```bash
npm ci                                        # once in a new worktree
node scripts/test.mjs MediaServerWatch        # one suite, or several names
node scripts/test.mjs --media                 # all of them
npm run test:media                            # those, then the coverage gate, lint and guidance check
```
A suite ends with `tDone`, which prints how many checks ran. A failed `tEqual` prints its label, expected and
actual, then stops the suite: the first failure hides the rest.

## Pick the level
| Testing | Use |
|---|---|
| A rule, label, parser or key | The pure function: `MediaServerPrimitives`, `MediaServerParsers`, `MediaServerCatalog`, `MediaServerWatch`, `MediaServerSeveral` |
| What the Task sends and makes of the answer | `tRoute`, run the op, check the result and `tRequests`: `MediaServerTask`, `MediaServerTaskBrowse`, `MediaServerEmbyTask`, `MediaServerEmbyLibrary`, `MediaServerJellyfin`, `MediaServerReports`, `MediaServerPlaylistCopy` |
| Store, profiles, sign-out | `MediaServerStore`, with the fake registry |
| The scene's part, late answers, first-run step | `MediaServerNavigation`, `MediaServerSetupNavigation`, with the fake nodes and `tEvent` |
| The hub | `MediaServerHubReads`, `MediaServerEmbyHub`, `MediaServerHubPlay`, `MediaHubSeason`, `MediaHubServerTitle` |
| Library scrolling, sorting, letters | The `MediaHubLetters` and `MediaHubLibrary` suites, with `tests/support/MediaHubScreen.brs` |
| What must hold in every mix | `MediaServerMixes`, `MediaServerLibraryMixes`, with `tests/support/MediaServerHomes.brs` |
| Matching and synced setup, as the other apps do it | The cases files, through `MediaServerSharedCases` |

Prefer the lowest level that proves the behavior.

## The fakes (`tests/support`)
- **Network**, `tests/support/MediaServerFakeHttp.brs`: `tRoute(method, part, status, data)` answers any
  address holding that part; a later route wins; `times` limits it. No route is status 0, a server that is off. A
  500 is one in trouble. An empty list is "has none". Test both off and empty: mistaking one for the other
  loses people's titles. `tBatches` tells "at once" from "one after another"; `tProbes` holds the addresses tried.
- **Registry**, `tests/support/MediaServerFakeRegistry.brs`: in memory; `tRegistryReset` between cases.
- **Nodes**, `tests/support/MediaServerFakeNodes.brs`: `tLastNode("MediaServerTask")` gives the task just made.
  Nothing runs: read its `request`, then call the observer with `tEvent(task, answer)`. For a late answer,
  change the profile or title in between.
- Only calls through `msHttp`, `msRegistrySection` and `msNewNode` can be replaced. New code that calls
  `CreateObject("roUrlTransfer")` or `CreateObject("roSGNode")` itself cannot be tested: go through the seam.
- Reset between cases what the code keeps in `m`: `m.store`, `m.silent`, `m.away`, `m.ahead`.

## Fixtures (`tests/fixtures/media-server`)
- `tFixture("emby/views")` reads `tests/fixtures/media-server/emby/views.json`. Every JSON file there is
  loaded by itself; nothing to register.
- Copy the shape from a real answer or the server's own API documents, with field names, nesting, casing and
  types kept, and long lists cut. Never invent a field. Say in the folder's README where it came from and what
  is not confirmed.
- Ids, names, addresses and tokens are made up (`token-secret`, `192.168.1.20`). Nothing of a real household.
- The Emby and Jellyfin files match the Android repository's, which checks them against real servers. Correct
  one there too. Never bend a fixture to make code pass.
- `sync-cases.json` and `title-match-cases.json` are the same file in all three apps. Change a case in all of
  them. A case this Roku cannot meet yet is named with its reason in `knownDifferences`; it fails once it passes.
- The recorded request lists hold homes to what they send. Change one only on purpose, and say why in the PR.

## Add a test or a suite
- A test: a `sub` in the suite's file, called from its `main`. Name what a person would notice in each label.
- A suite: `tests/<name>.test.brs` ending in `tDone("<name>")`, and one line in `mediaSuites` in
  `scripts/test.mjs` with the component files it loads. A file that defines a function the test stands in
  for is listed with `without`, naming those functions.
- Two loaded files with a function of the same name do not start ("a property of that name already exists"):
  leave the real one out with `without`, or rename yours.
- A new source file goes in the suite lists, in `scripts/media-server-files.mjs` when its name does not match, and
  in the `<script>` lines of the components that use it. The suites pass without the last one; the Roku does not.

## Gates
- `scripts/media-server-coverage.mjs`: every function in the listed files is called from a test, or for the
  three device seams has a stand-in in `tests/support`. It looks for the name followed by a bracket, so it
  proves a call, not a check. Keep `allowlist` empty. It also guards marks that must not reach sync.
- `scripts/lint-media-server.mjs`: unused variables, unreachable code, missing returns in the same files.
- `scripts/check-agent-guidance.mjs`: names in this guidance that no longer exist.
- The hub's own files and the player are outside the first two (doc section 16). Test them anyway.

## When a test fails
Find which side is wrong before changing anything: the code, the fake or the fixture. Compare the fixture with
its README and the API. Say in the PR which it was. Never lower a check, delete a case or widen a route to get past it.

What passes here was not seen on a Roku. Say so.
