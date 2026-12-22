---
name: playback-debugging
description: Find the cause of a playback fault in the Roku app from what a person sees - a channel that never starts, stops, buffers for ever, reconnects or goes silent, a frozen picture, a black screen after a channel change, "in use" or connection limit errors, AAC or HLS trouble, a mini player that retunes, a recording that will not resume, catch-up that opens the wrong time. Has a symptom table, the log lines and how to prove a cause with the off-device tests. Use before changing playback code.
---
# Debug a playback fault

Prove the cause with a failing test or a log line before you change code.

## 1. Pin it down
- Which source: Dispatcharr, M3U or Xtream. Which kind: live, film, recording, catch-up.
- Did it ever play? "Never started" and "stopped later" are handled by different code with different limits.
- Every channel or one. Does it play in another app at the same moment, and is another stream open?
- Audio setting, transport setting (Automatic is MPEG-TS), and what was done just before: zap, Back, profile.

## 2. From what is seen to the code
| Seen | Usual causes | Look at | Prove it with |
|---|---|---|---|
| Never starts, then the failure dialog | No data within 25 seconds, or 60 for a first Dispatcharr tune, for each try | `checkStartupPlayback`, `retryStartupPlayback` | StartupRecovery |
| Fails at once, no retry | The server refused: 401, 403, 429, stream limit; or the format | `nativePlaybackRefusal`, `nativeUnsupportedFormat` | PlaybackModel with the exact text |
| "In use" or a limit after a zap | The old stream was not freed yet, or a second reader is open | `commitChannelSwitch`, `stopPlayback`, `closeOwnedHlsSession` | PlayerLifecycle: order of stop and play |
| Plays, then the dialog on the second break | The one midstream reconnect was used; it is per tune | `retryInterruptedLive`, `m.liveRetryCount` | LiveRecovery |
| Buffers on and on after playing | Each stall is under 20 seconds, or a zap or source change is pending | `checkLivePlayback` | LiveRecovery |
| Picture frozen, sound or clock goes on | State is still "playing": nothing detects this alone. Recover is by hand | `recoverFrozenPicture`, `PlaybackBridgeTask` | Needs a Roku |
| Picture, no sound | Codec this Roku cannot decode; AAC not offered by the server | `checkPlaybackAudio`, `retryUnsupportedAacDecode` | AacStartup; the codec needs a Roku |
| One channel keeps using AAC on Auto | It was silent once and is remembered by `uuid`, also after its source changed | `checkPlaybackAudio`, `m.accountPreferences.aacChannels` | PlayerLifecycle |
| Long wait before anything with Always AAC | Waiting up to 20 seconds for the server's profile list | `deferRequiredAacTune`, `processAacWait` | AacStartup |
| HLS chosen: slow or refused | Session request answered 502 or 503; retried only with a short Retry-After | `scheduleBusyHlsMintRetry`, `checkHlsMint` | PlayerLifecycle |
| Channel stops right after a retry | A late "finished" of the old reader was taken for the new one | `ignoreOutgoingOwnedHlsFinish`, `ignoreOutgoingAacFinish` | StartupRecovery |
| Wrong channel after fast zapping | A late answer was used without checking who asked | `queueChannelSwitch`, `isCurrentTaskEvent` | PlayerLifecycle |
| Playback stops with no error text | Key or server access was withdrawn | `onRequestGateSnapshot`, `requestGateRendererAllowed` | RequestGateRenderer; the scene's part has no suite |
| Everyone's picture changed | A source switch acts on the server's channel, not on this viewer | `StreamSourceTask`, `checkSourceVideo` | StreamSourceTask |
| Mini player retunes | Something called `startPlayback` with a forced retune | `minimizePlayback`, `expandPlayback` | PlayerLifecycle |
| Keys do nothing after an error | The Video node still has focus | `focusFailureMessage` | OnDemandPlayer |
| Recording starts at the beginning | It was still growing, or the saved place is beyond the file, or the seek missed | `onDvrPlaybackReady`, `onDvrProgress` | OnDemandPlayer for the seek; saving has no suite |
| Growing recording ends early | The recording finished and the HLS files went away | `docs/DVR-HLS-HANDOFF-0.3.82.md` | OnDemandPlayer |
| Catch-up opens the wrong time | Offset of the playlist, or a start cut to the minute | `catchupRequestWindow`, `catchupSeekPlan` | CatchupModel |
| Catch-up place forgotten | The guide moved the program: start and end must match exactly | `catchupBookmarkMatches` | ArchiveController |

Do not read a 503 as "stream limit" without its text: a stopping channel, a full server and a dead source all
answer 503.

## 3. Logs
They print to the developer console of the Roku, which needs the owner's leave
(`docs/NATIVE-DEVICE-WORKFLOW.md`). The app's own Diagnostics screen keeps up to 80 events of the last hour.

| Line starts with | Means |
|---|---|
| `[playback] tuning channel` | A new tune. Two in a row without a zap is a retune nobody asked for |
| `[playback] state=` | Every state of the live node. Look at the time between "buffering" and "playing" |
| `[playback] code= ... detail=` | The player's own error, cleaned. The detail decides which recovery runs |
| `[startup-recovery] local retry 1/2` | Never started; retry within the user's budget |
| `[live-recovery] local reconnect 1/1` | Was playing; the only midstream reconnect of this tune |
| `[audio-recovery]`, `[aac-profile]`, `[aac-recovery]` | The AAC path: replaced decoder, profile list, late stop |
| `[hls-session]` | Session opened, busy retry, or closed with the server's status |
| `[picture-recovery]`, `[source-switch]` | Client counts before and after: more than one means others watch |
| `[cold-playback] kind= result=` | How a launch with a channel ended |
| `[on-demand]`, `[dvr-resume]` | Films, recordings and catch-up; whether the saved place was reached |

Lines are cleaned of addresses and keys, but host names can remain. Read each line before sharing it.

## 4. Prove it in the harness
The suites fake the node: `m.video` is a plain object with `state`, `control` and `content`.
1. Copy the setup sub of the nearest suite and set the state you believe led to the fault.
2. Call the handler (`onVideoState`, `retryInterruptedLive`) and check `m.video.control`, the budget counters
   and whether the content node was replaced.
3. For a late event, replace the node or task first, then deliver the old event.
4. Time comes from a clock object in the watch. Replace it with one that returns the milliseconds you need.

The harness cannot show decoding, real timing, or in which order a Roku delivers events. When the fault
depends on these, say that the cause is a guess and name the log line that would settle it.

## 5. Before you call it fixed
- Live, film, recording and catch-up are separate paths: does the other player have the same fault?
- Check it with a zap pending, a pause, the mini player, radio, and a profile switch in between.
- Total tries did not grow, and nothing opens a second stream.
- `docs/LIVE-RECOVERY.md` and other dated notes state limits of their time. The code has the current ones.
