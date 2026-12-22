---
paths:
  - "source/MediaServer*.brs"
  - "source/ProfilePlex.brs"
  - "components/MediaServer*"
  - "components/MediaHub*"
  - "components/Media{ButtonRow,Card,Episode,LetterJump,Person,Pill,Player,PlaylistBatch,ReadyWatcher,XtreamIndex}.*"
  - "components/MediaNavigation.brs"
  - "source/DispatcharrSync*.brs"
  - "components/DispatcharrSync*"
  - "tests/MediaServer*.brs"
  - "tests/MediaHub*.brs"
  - "tests/support/Media*.brs"
  - "tests/fixtures/media-server/**"
  - "scripts/*media-server*.mjs"
---
# Media servers (Plex, Emby, Jellyfin, request server)

`docs/MEDIA-SERVERS.md` explains how this works. Read the section you need before changing it. Start any
change with the media-server-change skill, and any fault with the media-server-debugging skill.

- Any mix must work: a playlist, Plex, Emby and Jellyfin, one or all or none. Never assume one server or
  one copy of a title. Loop over `msOtherKinds` or `msOthersOn` instead of naming Emby or Jellyfin.
- Key forms are stored and permanent. Plex keys stay bare; others are `<kind>-<server id>:<id>`. Make and
  read them only with the functions in `source/MediaServerKeys.brs`.
- "No answer" is not "has none". A reading call gives `invalid` for no answer. Never clear a key, row,
  library or sign-in because a server was silent; check `serverSilent` first.
- Nothing slow on the render thread: no requests, no large JSON, no loop over a library. That work goes in
  `MediaServerTask`, and a task's answer is used only for the title, tab, search, profile and session that asked.
- Every task that is replaced loses its observers and gets `cancelRequested`. Use `runTask` in the hub;
  elsewhere call `tagTaskForCurrentUser` and check the answer yourself.
- Read every server, stored and synced value with `msText`, `msNumber`, `msTime`, `msArray`, `msMap` or
  `msTrue`. Epoch milliseconds need `msTime`; `int()` wraps them.
- The registry is 32 KB for the whole app. A stored list has a bound, an entry holds little, and nothing
  is written per card or per tick. Write with `msStoreWrite` and only the fields that changed.
- A read added to a screen joins the group asked at once (`askTogether`). Never a request per card. A home
  with only Plex sends exactly the requests recorded in `tests/fixtures/media-server`.
- One title page in the hub for every title, server-only ones too. Do not add another.
- One episode and one place for a title everywhere: use `placeButtons`, `msStartAt` and `msShowNext`, never
  a pick of your own. Reports to Emby and Jellyfin go through `tellInOrder`.
- A watch update belongs to the sign-in it was made with. Code that ends or replaces a sign-in also writes
  `msLetGo`, and code that holds an update after a request checks `msStillSignedIn` first.
- Tokens go in headers, never in an address, key or log line. Plex art addresses are the one exception
  and are never printed. A password is sent once and never stored.
- The playlist's API key goes only to the playlist's own host.
- This Roku reads synced setup and never writes it. Marks for titles only a server has never reach a sync
  row: `msShareableMarks` is the checkpoint. An older app must keep working with anything new.
- Names in text come from `msServerName`, `msRequestsName` and `msPlayLabel`. A new badge text gets its
  color in `msBadgeKind`, with a test. Same words as the Android and Apple apps.
- Anything people would notice, beyond badges and play buttons that follow the rules, needs a mockup and
  the maintainer's yes first.
- `tests/fixtures/media-server/sync-cases.json` and `title-match-cases.json` are shared with the Android
  and Apple apps: change them in all three.
- No request, row or timer for a home with no server signed in.
- A new `.brs` file needs its `<script>` line in every component that uses it.
- Run `npm run test:media` before a PR. It proves logic only. Never say something was tried on a Roku when
  it was not.
