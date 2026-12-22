---
paths:
  - "source/{Dvr*,CatchupModel,RecordingSeekModel,XtreamArchiveModel}.brs"
  - "components/{Dvr*,CatchupTask,MediaNavigation}.*"
---
# Recordings and catch-up
- The server records and stores. The app never keeps video (`docs/DVR-SERVER-ONLY-SCOPE.md`).
- Scheduling is one POST and is not safe to repeat. `scheduleRecording` reads the list first, but that only
  narrows the gap: keep the UI guard on `recordTask`, and do not drop the observer of a submitted task.
- Never build a play address from a path the server sends. `recordingPlaybackPlan` makes it from the numeric
  id, after a fresh status read. A growing recording plays as HLS and saves no resume place.
- A recording's place is kept by recording id, a catch-up place by channel `uuid` with exact start and end.
  When the guide moves a program by a second, the saved catch-up place no longer matches.
- Catch-up seeks open a new session at a whole minute (`catchupSeekPlan`). They are not seeks in the stream.
- An open catch-up session holds a provider stream. Every way out must reach `releaseArchive`.
- Check times with `catchupRequestWindow` after the playlist's offset. Never clamp them: that picks another
  program.
