---
name: add-media-server
description: Checklist for adding another media server type (for example a new Emby-like or Plex-like server) beside Plex, Emby and Jellyfin in the Roku app, or for finding every place a server kind is named. Use when asked to support a new kind of media server, or when a kind-specific branch is missing somewhere.
---
# Add a media server type

Read `docs/MEDIA-SERVERS.md` first, sections 2 to 6 above all. Work in this order, one PR per part if it is
large, tests with each part (media-server-mocks skill). Jellyfin was added beside Emby this way: read
`source/MediaServerJellyfin.brs` and `tests/MediaServerJellyfin.test.brs` as the smallest example.

## 1. Before code
- Get the server's API from its own documentation or a real answer: sign-in, libraries, titles with TMDB ids,
  episodes, resume and next up, stream, play reports, marks, images. Write down the version. Mark what is not
  confirmed.
- Settle with the maintainer: its name in text, how people sign in, its place in name order, whether the
  request server can sign in with it. Agree the key prefix, synced part names and wording with the
  Android and Apple apps: they are permanent.
- Save fixtures of real answers in `tests/fixtures/media-server`, in a folder of its own with a README.

## 2. The kind and its keys (`source/MediaServerKeys.brs`)
- Add it to `msOtherKinds`, in name order. The card field is the kind in lower case and "Key" (`msKeyField`);
  the prefix the kind in lower case and a dash (`msServerTag`).
- These name kinds one by one and need the new one: `msKeyTag`, `msKeyLabel` (anything unknown is called
  Jellyfin), `msTaggedKey`, `msCardKeys`, `msTakeServerKeys`, `msTakeSilentKeys`.
- Keys of every other kind must read as before: extend `tests/MediaServerSeveral.test.brs`.

## 3. Requests and parsing
- If it answers like Emby, use the shared path with its own root, headers and paths: `msServerRoot`,
  `msServerHeaders`, `msUserPath`, `msMarkPath`, `embyFields`, `embyViewsPath`, `embyResumePath`,
  `embyNextUpPath`, `embyItemPath`. If not, give it files of its own that return the same item shape
  (`msEmbyItem`), and branch where the Task branches by kind.
- `requestKind` turns `request.service` into a kind and knows two.
- **Trap**: the shared functions take `kind = "Emby"` as a default. A call that forgets the kind compiles and
  asks Emby. Search every call when you add a kind.
- Token in a header. Address rules as in `msEmbyAddress`: home network http, internet https.

## 4. Sign-in and store
- An account in the store under the kind in lower case, with the shared fields (`keepEmby`), its change time
  and its hidden list. `msSignOutChanges`, `msOthersPart` and `msHasOther` must cover it.
- Never keep a password. Decide what a second sign-in does to the first (Jellyfin ends it for the same
  device id).
- Hub settings and sign-in: `embySettingLines`, `embySettingActions`, `hubKind`, `startEmbySignIn`,
  `forgetEmbyLists`. First-run step: `startMediaSetupSignIn`, `mediaSetupServerDone`, `msSetupCopy`,
  `msSetupDoneCopy`. `openMediaHub` names the screens that may open with nothing signed in.

## 5. Lists that name each kind
Search for `Emby: [], Jellyfin: []` and for `jellyfin` in `source` and `components`. Known places:
`askHomeRest`, `askSourcesTogether`, `askHeldAhead`, `opEmbyWatch`, `onPlexIndex`, `linkCopies`, `msCard`,
`msEpisodeKeys`, `msPageEpisode`, `placeButtons`, `msBadgeKind`, `opAdoptAccount`, `msSyncedSetup`.

## 6. Playing and watch state
- Stream: direct file when the Roku can play it, else the server's HLS (`msEmbyStream`). Quality steps come
  from `msQualities`. The intro for Skip Intro, if the server knows it.
- Reports: what it wants for start, progress, pause, stop, watched and not watched (`reportSteps`), and how a
  transcode ends (`endStream`). Every way a play ends must close it.
- Check units both ways, and Continue Watching: does the server list resume and next up, twice, or finished ones?

## 7. The request server
Which sign-in it uses for this kind (`seerrEmbySignIn`), the number it reports for it (`msSeerrUses`), what is
said when it is set up for another (`msSeerrRefusal`).

## 8. Sync
Its setup part and sign-in part, read in `source/ProfilePlex.brs`. An app without the kind must ignore both
(`sync-cases.json` gets a group for it, in all three repositories). This Roku never writes them.

## 9. Words
Badges, play buttons and settings only: no new screen, row or layout unless the maintainer asked. `msNamesFor`
gives the names. No sentence may still say "Emby or Jellyfin" and mean "every server that is not Plex".

## 10. Tests and wiring
- `homes` in `tests/support/MediaServerHomes.brs` doubles: every mix of the playlist and the servers, new kind
  included. The homes without it must send exactly what they sent before: record their requests before you
  start, as `tests/fixtures/media-server/requests-before-jellyfin.json` was.
- A suite for its requests and parsing, and its cases in the letter, library and report suites.
- Register suites in `scripts/test.mjs`, files in `scripts/media-server-files.mjs` when their names do not
  start with MediaServer, and `<script>` lines in the component `.xml` files.
- Add it to `docs/MEDIA-SERVERS.md`: a section of its own, the tables, and the places above if they changed.
- Run the media-server-reviewer and media-server-parity agents. List what only a real server and a real Roku
  can show.
