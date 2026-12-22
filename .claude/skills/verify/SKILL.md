---
name: verify
description: How to check a change to the Roku app before calling it done - which suites and npm scripts belong to which code, how to run one suite, how long each takes, what the off-device interpreter cannot show, what needs a real Roku and the owner's leave, and how to report what was not run. Use after changing any .brs, .xml or script, before a commit or PR, and when a test run fails for no clear reason.
---
# Check a change

## Commands
Install once per worktree with `npm ci`. The suites start `node_modules/brs` from the repository root.

| Command | Proves | Time |
|---|---|---|
| `node scripts/test.mjs GuideModel XmltvModel` | The named suites only | 4 to 25 seconds each, slow ones below |
| `npm run check` | The code and the XML components compile | About half a minute |
| `npm test` | All suites, then the setup and fixture checks | Many minutes |
| `npm run test:package`, `npm run test:tools` | The ZIP checks; the device tools, with no device | Short |
| `npm run verify` | All of the above, plus the built ZIP | 20 minutes or more |

PlayerLifecycle and DispatcharrSyncAckStore each took about 8 minutes on a busy Windows machine.
ColdLivePlayback runs the PlayerLifecycle tests once more. Run these three, `npm test` and `npm run verify`
in the background. A run cut off by a tool timeout is "not run", neither a pass nor a failure.

## Which suites
| You changed | Run at least |
|---|---|
| `components/AerioScene.brs` | PlayerLifecycle, ColdLivePlayback, ConnectionNavigation, MemoryCleanup |
| Startup, reconnect, AAC, failure text | StartupRecovery, LiveRecovery, AacStartup, PlaybackFailure, PlaybackModel, PlayerLifecycle |
| Films, recordings and catch-up player | OnDemandPlayer, MediaSessionModel, RecordingSeekModel, ArchiveController |
| Source switching, radio, remote keys in the player | StreamSourceTask, RadioPresentation, VideoInput, PlayerRemoteInput, PlayerOkHold |
| Guide drawing, keys, settings | GuideModel, GuideInput, GuideRemoteInput, GuideMenu, GuideSettingsModel, GuideEmptyState |
| Guide loading, mapping, XMLTV | GuideTaskCache, GuideMappingFallback, MappingTask, MappingDetailModel, XmltvModel, MetadataCacheModel |
| Logos, now and next, history | LogoCache, NowNextModel, GuideHistory, RecentHistory, LineupHistoryReconciliation |
| Dispatcharr Sync | Every suite whose name starts with DispatcharrSync, UserProfileStore, UserProfileManagementPolicy |
| Requests and keys | HttpTransport, HttpPolicy, RequestGateModel, RequestGateTask, RequestGateRenderer, ConnectionAuthTask |
| M3U, Xtream | M3uModel, XtreamModel, XtreamTask, XtreamGuideOverride, XtreamArchiveModel |
| Saved settings and connections | PreferenceModel, ConnectionStore, UserProfileScope, UserProfileScopeStore |
| Recordings, catch-up | DvrRecordingModel, DvrNavigation, DvrView, CatchupModel, CatchupTask |

A suite loads only the files listed for it in `scripts/test.mjs`. So:
- a new suite must be added there, or it is an "Unknown suite" and never runs;
- a function you call from another file may be missing in a suite you did not touch. Run every suite that
  loads the file you changed: search `scripts/test.mjs` for its name.
- ChannelProfileModel and ProfileTask cannot be named. They run only with the whole of `npm test`.

## Reading a failure
- A failed check is a `stop`. The interpreter prints "Not implemented", then "Failed suite". That is your
  check failing, not a gap in the tool. Print the value just before the `stop` to see it.
- "Unknown suite" is a wrong name. Nothing after it ran.
- `npm test` ends with a `python3` step. On a machine without `python3` it fails there after all suites
  passed: say exactly that, do not call the run green.

## What these checks cannot show
The interpreter is not a Roku. It has no SceneGraph, focus, decoder, textures or memory limit. Two traps:
- it lowercases the keys of parsed JSON, and `ParseJson` takes no "d" option. Code that needs exact keys or
  doubles has a seam in the tests (`m.syncJsonParser`), so those suites cannot prove it;
- literals often have type "Integer" here and "roInt" or "roInteger" on a device. Test the value with
  `GetInterface` or an existing helper, not one type name.

`npm run check` proves names and syntax inside a component. It does not prove that a field exists on a node.
A new `.brs` file needs a `<script>` line in every component that uses it.

## On a real Roku
Ask first, every time: there is one developer slot, installing replaces the app in it, and other work may be
using it. `docs/NATIVE-DEVICE-WORKFLOW.md` has the steps, the evidence and how to put the release back. Never
change the device's settings to make a tool work, and never put its address or password in a file or a
command line. Needed for: picture and sound, startup and recovery timing, focus and remote keys, first paint,
memory, and anything read back through native JSON. A screenshot does not prove picture or sound.

## Reporting
List the commands that ran, with their results, and the ones that did not. For device behavior write "not
tried on a Roku" and name what to look at there.
