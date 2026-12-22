---
paths:
  - "source/{PlaybackModel,HttpPolicy,RadioModel,VideoGeometry,VodPlaybackSupport,MediaSessionModel}.brs"
  - "components/{AerioScene,AerioVideo,OnDemandPlayer,StartupRecovery,LiveRecovery,AacStartup}.*"
  - "components/{ColdPlayback,PlaybackFailure,HlsSessionLifecycle,RadioPresentation,PlayerOptions}.*"
  - "components/{PlaybackBridgeTask,StreamSourceTask,HlsSessionTask}.*"
---
# Playback
- `AerioScene` owns the one live Video node; full screen and mini player share it. Start a channel only with
  `startPlayback` or `queueChannelSwitch`. Films, recordings and catch-up use the second node, in
  `OnDemandPlayer`.
- Stop the first reader before a second one starts: many accounts allow one stream. The one exception is
  picture recovery (`PlaybackBridgeTask`), which holds a second client for up to 12 seconds, by hand only.
- A tune has two budgets: the user's `liveStartupRetries` and one midstream reconnect. The reconnect spends
  what is left of the first (`retryInterruptedLive`). Never add a third retry that ignores them.
- 401, 403, 429, a connection limit and a 503 that says the channel is stopping are not reconnected
  midstream.
- Never reuse a content node: clone it without children, and compare with `isSameNode`. Stop events arrive
  late.
- For MPEG-TS, `streamFormat` is `ts`. Dispatcharr's own word `mpegts` gave "no playable tracks".
- Send Dispatcharr's key as `X-API-Key` on media, never as Authorization: its proxy passes that one upstream.
  A direct M3U or Xtream stream gets no key.
- Every new outcome must reach `settleColdPlayback`, or the launch beacon waits for its timeout.
- Text from the player goes through `sanitizePlaybackDiagnostic` before it is shown, logged or kept. Read
  its output through before you paste it into an issue.
- Switching a source changes the picture for every viewer. It needs an admin and is never repeated by itself.
