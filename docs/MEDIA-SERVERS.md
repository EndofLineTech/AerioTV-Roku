# Media servers (Plex, Emby, Jellyfin) and the request server

How the media server feature of the Roku app works, for anyone changing it. The short rules are in
`.claude/rules/media-server.md`; the order of work is the media-server-change skill.

A household can have a playlist (Dispatcharr, Xtream or M3U), Plex, Emby and Jellyfin in any mix, plus
one request server (Overseerr, Jellyseerr or Seerr, called Seerr here). Movies and TV Shows then open
one screen, the media hub, which shows the titles of all of them as one library. With no media or
request server signed in, none of this runs: Movies and TV Shows open the playlist's own pages.

## 1. Map

`source/` holds pure functions with no nodes and no network, tested directly. `components/` holds
screens and the task that talks to servers.

| File | What it does |
|---|---|
| `source/MediaServerModel.brs` | Type-safe readers (`msText`, `msTime`), title matching, cards, badges, Plex and Seerr parsing |
| `source/MediaServerKeys.brs` | Server kinds, key forms, server names, rows kept for a server that is off |
| `source/MediaServerStore.brs`, `source/MediaServerRegistry.brs` | Sign-ins and settings in the registry, per profile |
| `source/MediaServerEmby.brs`, `source/MediaServerJellyfin.brs` | Emby and Jellyfin parsing, addresses, sign-in answers |
| `source/MediaServerStream.brs` | Headers, path roots, stream address and play reports for Emby and Jellyfin |
| `source/MediaServerTogether.brs` | Joining several servers' copies: cards, Continue Watching, episodes, play buttons, marks |
| `source/MediaServerLists.brs`, `source/MediaServerLibrary.brs`, `source/MediaServerLetters.brs` | Watchlist, Ready to Watch, merging sorted sources, sorting, filters, the letter rail |
| `source/MediaServerWatch.brs` | Watched at 90%, same length, held reports, which place is newer |
| `source/MediaServerTitle.brs` | A title page's details, facts, status card, play button text |
| `source/MediaServerSetup.brs`, `source/MediaServerRules.brs`, `source/MediaServerProbe.brs`, `source/MediaServerArt.brs` | First-run step text, who may request, choosing an address, Browse tile art |
| `source/ProfilePlex.brs` | Reads another device's sign-ins and setup from the Dispatcharr Sync record |
| `components/MediaServerTask.brs` | The Task: one `request.op` per run, Plex and Seerr calls, For You, Library, title, requests |
| `components/MediaServerEmbyTask.brs`, `components/MediaServerEmbyLibrary.brs` | The Task's Emby and Jellyfin half; asking all servers at once |
| `components/MediaServerReports.brs`, `components/MediaServerPlaylistCopy.brs` | Telling every copy where a title is; finding a server title in the playlist |
| `components/MediaServerHttp.brs`, `components/MediaServerNodes.brs` | The only network calls, and the only node factory tests replace |
| `components/MediaXtreamIndex.brs`, `components/MediaPlaylistBatch.brs`, `components/MediaLetterJump.brs`, `components/MediaServerArtFetch.brs` | Xtream title index, playlist searches four at a time, opening the library at a letter, Browse art |
| `components/MediaHub.brs`, `components/MediaHubCategories.brs`, `components/MediaHubTitle.brs` | The hub: For You, Library, Browse, search, settings; Library header; the title page |
| `components/MediaServerEmbyHub.brs`, `components/MediaServerHubPlay.brs` | The hub's Emby and Jellyfin settings and sign-in; moving the playlist's place along with a server play |
| `components/MediaPlayer.brs`, `components/MediaServerPlayback.brs` | Plays a server title; reports in order |
| `components/MediaServerNavigation.brs`, `components/MediaServerSetupNavigation.brs` | Where the hub joins the app scene; the first-run sign-in step |
| `components/MediaReadyWatcher.brs` | Looks now and then for requests that arrived |
| `components/MediaCard.brs`, `components/MediaEpisode.brs`, `components/MediaPerson.brs`, `components/MediaPill.brs`, `components/MediaButtonRow.brs` | What rows and grids draw |

`components/MediaNavigation.brs` is the playlist's own video on demand and catch-up, not this feature;
it calls `playlistPlexProgress` and `openMediaHub`. `components/VodView.brs` is the playlist's pages.

A `.brs` file only exists for a component that lists it. A new file, or a call into a file a component
did not use before, needs a `<script>` line in every component that reaches it: `components/MediaServerTask.xml`,
`components/MediaHub.xml`, `components/MediaPlayer.xml`, `components/MediaReadyWatcher.xml` or
`components/AerioScene.xml`. The unit tests load their own lists and do not catch a missing line.

## 2. What a server kind supplies

There is no interface to implement. A kind is the string "Plex", "Emby" or "Jellyfin". `msOtherKinds`
lists the kinds that are not Plex, in name order, and most code loops over it or `msOthersOn` (those
signed in). Emby and Jellyfin share one path: the `emby...` functions of the Task take a kind, and the
ops serve Jellyfin when the request says `service: "Jellyfin"`. Plex has its own functions.

A kind supplies: a stored account (`msAccount`: id, name, address, token, userId, userName, libraries), a
key prefix and card field (section 4), its root, headers and paths (`msServerRoot`, `msServerHeaders`,
`msUserPath`, `msMarkPath`), parsers that give the shared item shape (`msEmbyItem`), a sign-in, a stream
(`msEmbyStream`), play reports (`msEmbyReport`), and its part of a synced setup (`msSyncedSetup`).

Rules for every reading call and parser:

- A reading call returns `invalid` when the server gave no usable answer, and an empty list only when
  it answered with none. Several list helpers return an empty list either way; they call `noteSilent`
  on the way, so read `m.silent` or `serverSilent` before taking "none" for the truth.
- Parsers never crash on a missing field, a wrong type or a number sent as text. Read every field with
  `msText`, `msNumber`, `msTime`, `msArray`, `msMap`, `msTrue` or `msFlag`.
- Shared times are seconds since 1970, lengths and positions seconds. Emby and Jellyfin send ticks, ten
  million a second (`msEmbySeconds`, `msEmbyTicks`), Plex milliseconds. Synced change times are epoch
  milliseconds, past 32 bits: `msTime`, never `msNumber` or `int()`.

## 3. Threads and tasks

- The scene, hub, player, cards and ready watcher run on the render thread. It may not use
  `roUrlTransfer` (so `msEncode` uses `encodeUriComponent`) and anything slow there freezes the remote.
  Requests, large JSON and long loops belong in `MediaServerTask`.
- The hub starts work only through `runTask` in `components/MediaHub.brs`: one task per slot, a newer
  request replacing the older. It stamps the request with a token and `slotFor` drops an answer whose
  token is not the slot's current one. `stopTask` removes the observers, then sets `cancelRequested`.
  The token is not enough when a screen is drawn from memory and starts no task: the older task is then
  still the current one. Stop it, or compare its request (tab, search, list), as `showLibrary` does.
- Rows from `partial` are not a finished read. A read stopped half way must be asked again (`m.homeAge`).
- A task checks `m.top.cancelRequested` between requests and after waiting, and publishes nothing once
  it is set. `partial` carries rows before the final `result`.
- Each task calls `msPinOwner` as it starts, so what it stores goes to the profile it began for.
- Tasks started outside `runTask` need the same care by hand: `tagTaskForCurrentUser` when made,
  `isCurrentTaskEvent` or an equal check of profile and session when the answer lands, observers
  removed when replaced. `onServerPlayed` shows the check.
- Associative arrays are copied each time they cross a field. A task cannot change the caller's card,
  and reading `m.top.config` in a loop copies it each time: read it once.
- Plain names in the Task (`m.store`, `m.silent`, `m.away`, `m.ahead`) live for one request.

## 4. Ids and keys

| Form | Means | Where |
|---|---|---|
| `12345` | A Plex rating key, always bare | `card.ratingKey` |
| `emby-<server id>:<item id>` | An Emby title | `card.embyKey` |
| `jellyfin-<server id>:<item id>` | A Jellyfin title | `card.jellyfinKey` |
| `movie:<tmdb id>`, `series:<tmdb id>` | A card whose TMDB id is known | `card.key` |
| `plex:<rating key>`, a tagged key, `playlist:<id>` | A card without a TMDB id | `card.key` |
| `collection:<id>`, `brand:<id>` | Browse tiles | `card.key` |

- These forms are stored in the watchlist, Ready to Watch, hidden titles and held reports. They never
  change meaning. A new form must leave every stored one readable, with a test.
- Make and read keys only with `msServerKey`, `msKeyTag`, `msKeyId`, `msIsTaggedKey`, `msKeyLabel` and
  `msTaggedKey`. `msKeyTag` knows its prefixes by name, and `msKeyLabel` calls any tagged key that is
  not Emby's Jellyfin's: both change with a new kind.
- A bare Plex key does not say which server it came from. Held Plex reports store the server's id beside
  it, and `flushPlexReports` drops one from another server.

## 5. Several servers at once

- One title is one card, however many servers have it. `msCardsTogether` joins cards, `msGoingTogether`
  Continue Watching, `msEpisodesTogether` episodes; `msTakeServerKeys` moves a copy's keys onto the card.
- Where one server must speak for a title (text, artwork), the first by name does: Emby, Jellyfin, Plex.
- `askTogether` sends what a screen needs to all servers at the same time and keeps the answers for
  `takeAhead`. A read added to a screen goes into the lists it is given (`homePathsAll`, `viewPathsAll`,
  `searchPathsAll`), or a home with several servers waits for it alone.
- A home with only Plex sends exactly the requests it sent before other kinds existed, held by
  `tests/fixtures/media-server/requests-plex-only.json` and `requests-before-jellyfin.json`.
- Signing out of one server clears only its part (`msSignOutChanges`). The request server goes with the
  account it was signed in with; the watchlist and Ready to Watch go only with the last server.

## 6. A server that is off, and account or profile changes

- `noteSilent` remembers a server that gave no answer (status 0) or a 5xx. After status 0 it is not
  asked again in that request (`serverAway`), so one screen waits one time limit.
- Results carry `silent`, the tags of those servers ("" is Plex). `msKeepSilentRows` puts the titles only
  they have back into the rows that hold server titles (`msServerRow`), and `msLibraryEmpty` says "The
  media server did not answer. Open Library again to try once more." instead of calling it empty.
- A watch report or favorite a server did not take is held in the registry and sent later
  (`msPendingAdd`, `sendHeldFavorites`), unless the server saw the title since or 30 days passed
  (`msPendingStale`). A mark that fails in a home with only Plex is not held; the page says so.
- The request server tries its home address first, for 2.5 seconds (`seerrBase`). A 403 can mean an ended
  session, so `seerrSessionGone` asks who is signed in before believing it.
- Profiles share one sign-in unless one arrives through Dispatcharr Sync or the household keeps accounts
  apart. `msStoreOwner` names the profile in use, `msStoreSection` picks its own section or the shared
  one. Call `msStoreOwner` before anything reads the store for a new profile.
- On a switch the scene empties the hub's `config` and closes the player (`resetMediaNavigation`).
  Anything new kept in memory for a profile must be dropped there or checked on arrival.
- Only admin and user roles see the hub (`mediaHubAllowed`): a child's limits are the playlist
  server's, which media servers know nothing of. Requests also need `msRequestsAllowed`.

## 7. Library data, bounds and the registry

- **For You** (`opHome`) rows, in order: Continue Watching, Ready to Watch, Recommended for You,
  Trending, Popular, Upcoming, New in Your Library, Watchlist, My Requests. It is asked again
  every 60 seconds while it is on screen and nothing plays, so each request there costs once a minute.
- **Library** (`opLibrary`) merges every source in the chosen order as you scroll, with one place kept
  per source. A source that cannot sort that way goes last, and `msSortNote` says so by the count.
- **Letters** (`opLetter`) finds where a letter starts in every source and reads both ways from there.
- **Browse** holds studios, networks and collections; their art comes from TMDB with the person's own key.
- **Ready to Watch** (`opReady`) is checked 45 seconds after start, then every ten minutes, or a
  minute later while something plays.

| What | Bound |
|---|---|
| One answer | 4 MB |
| Library page | 60 titles |
| Plex index, Emby and Jellyfin index | 5,000 titles each |
| Xtream index | 15,000 rows a kind, one file in `cachefs:`, rebuilt daily |
| Playlist lookups for badges | 120 a refresh, 4 at a time; a match is remembered an hour, a miss 30 minutes |
| Continue Watching, Recommended, New, My Requests | 12, 20, 20 (30 days), 10 |
| Watchlist, ready titles, dismissed, waiting requests | 25, 12, 60, 100 |
| Held reports, held favorites, titles hidden from Continue Watching | 50 each |
| When a playlist title was last played here | 200 |

The whole account state is one JSON text in the registry (`msStoreWrite` reads, changes and writes all of
it, then flushes). Roku gives an app 32 KB of registry for everything, playlist settings and profiles
included. So every stored list needs a bound, entries hold only what drawing them needs, and nothing
is written per card, per row or per tick. Titles, episodes and posters never go in the registry.

## 8. Matching

- `msMatch` is the one rule: the same TMDB id, else the same cleaned name and year. Different TMDB ids
  never pair. A name without a year, or one that two titles share, is left alone rather than guessed.
- `msCleanTitle` drops playlist prefixes, accents and punctuation. `msPlaylistYear` reads a year from the
  name when the playlist gives none. `msPlexIndex` and `msPlexLink` do it for a whole list at once.
- A short first word is usually part of the title ("Dune: Part Two", "CSI: Miami"). `msStripPrefix` holds
  the few marks that count as a prefix, for matching and for search (`msSearchTitle`). A wrong pair plays
  the wrong film and marks it watched; a missed one only costs a badge.
- `components/MediaXtreamIndex.brs` keeps cleaned names on disk for a day. Raise its version in both
  places when cleaning changes, or old names are compared with new ones.
- `tests/fixtures/media-server/title-match-cases.json` is the same file in the Android and Apple apps. A
  rule change starts there.

## 9. Watch state

One title has one episode and one place, wherever it was last played: the playlist here, or any
server from any app. Every play button, the episode strip and Continue Watching name the same one.

- **Rules**: watched at 90% (`msWatchedAt`); a place is only shared between copies of about the same
  length, within 120 seconds or 5% (`msSameLength`); copies only count as the same title when their
  TMDB ids agree (`otherCopies`).
- **Which episode**: `placeButtons` takes the playlist's next episode (`msPlaylistNext`) unless a server
  saw a newer one, through `msShowNext` and `msTakePlace`. `msStartAt` picks the newer place. In
  Continue Watching a server must be more than two minutes ahead to win over the playlist (`msPlaylistGoes`).
- **Playlist to servers**: `playlistPlexProgress` reports every ten seconds, watched once at 90%, and
  stopped, through op `playlistPlayed`. Opening a playlist title's page asks where the servers are
  (`onVodDetailOpened`, op `playlistPlexState`) and takes a newer place with `msPlexMarkPatch`.
- **Server to playlist**: the player's `progress` goes to `onServerProgress`, op `playlistCopy` finds the
  playlist's copy, and the scene saves it in `onServerPlayed`, for the same profile and session only.
- **Server to server**: `opPlayReport` tells every other copy. Emby and Jellyfin want start, progress and
  stop under one play session, in order: `tellInOrder` sends one at a time, `reportSteps` builds them.
- **Marks**: `opPlexMark` marks every copy (`markEverywhere`); a season is marked eight episodes at a
  time. Emby and Jellyfin cannot take a title off Continue Watching, so this Roku hides it
  (`msGoingHide`) until it is played again.
- The setting "Update Plex from playlist playback" (`playlistWatch`) off keeps the playlist and the
  servers apart both ways.
- A server title never gets a playlist row under the server's id.

## 10. Title pages

With a media or request server signed in there is **one title page**: `openTitle` in
`components/MediaHubTitle.brs`, filled by `opTitle`. Every card picked in the hub opens it: a playlist
title, one only a server has, one on both, or one that can only be requested. Nothing on it depends on
where the title was picked. Do not add a second page, header or episode list for server titles.

This is not yet the whole app. The playlist's own page in `components/VodView.brs` still exists:

- "Play from Playlist" and "Episodes in Playlist" close the hub and open the playlist's page
  (`onMediaPlaylist`), which plays the title or lists its episodes; Back returns to the hub
  (`reopenMediaHub`). The hub's season pills and episode strip hold only episodes a server has.
- A home with no media or request server, and a child profile, only ever see the playlist's page.
- `openVodLibrary` in `components/MediaNavigation.brs` is the one way into Movies and TV Shows. It tries
  `openMediaHub` first, unless `m.mediaBypass` is set, and falls back to the playlist's page.

The Android app has one page for all of these. Moving Roku's playlist episodes into the hub
would be a visible change, so it needs the maintainer's yes first.

## 11. Sync, sharing and old apps

Devices in one home run different versions and platforms, some without this feature.

- This Roku only **reads** setup; it never writes it. `adoptProfileSignIn` runs op `adopt` when a profile
  becomes active, only with Dispatcharr Sync on, a Dispatcharr playlist, and an admin or user role.
- `msSyncedSetup` reads the household's parts (Plex, request server, separate accounts, Emby,
  Jellyfin, which sign-in the request server uses). `profilePlexAccount` and `profileServerAccount` read
  the profile's own sign-ins. `profilePlexIsNews` and the stored change times decide whether one is
  newer than what this Roku has, so an old sign-in does not undo a sign-out.
- A synced value may be missing, of another type or from a newer app. Never compare one with `true`,
  call a string function on it or pass it to `int()` before reading it with the readers of section 2;
  the wrong type crashes the Task.
- Local marks for titles only a server has must never reach a sync row: an app without the feature
  draws them as blank tiles. `msShareableMarks` is the one checkpoint. The coverage script fails when a
  sync file reads watchlist or hidden marks without it, or touches the media server store.
- `tests/fixtures/media-server/sync-cases.json` is the same file in the Android and Apple apps.

## 12. Words, badges and buttons

- `msServerName`: "Plex" (or the one kind signed in), "Media Server" with several. `msRequestsName`
  is the server the request server adds titles to. Never write a kind as a literal where the title may
  come from another.
- Badges come from `msBadge`, `msPageBadges` and `msDownloadTag`: "In Playlist", "On Plex", "Plex +
  Playlist", "Partly on Plex", "Requested", "Request", "Downloading 45%". `msBadgeKind` picks the
  color from the text, so a new text needs a case there with a test.
- Play buttons come from `msPlayLabel`: "Play from Plex", "Resume from Plex · 42 min left", "Resume S2
  E5 from Playlist". Order on the page: playlist, then servers by name, status, Watchlist, the request,
  More. With nothing to play, the request comes first. The first button is filled.
- Request text comes from `msRequestLabel`: "Request", "Get on Plex" when the playlist already
  has the movie, "Request All Seasons", "Request Missing Seasons".
- The Android and Apple apps use the same words. The screens' rules are in the media-server-screens skill.

## 13. Emby

- Root `<address>/emby`; headers `X-Emby-Authorization` and `X-Emby-Token` (`msEmbyHeaders`).
- Sign-in: found on the home network by a UDP question on port 7359 (`msEmbyReplies`), a typed address
  (`msEmbyAddress`: at home http and port 8096 when not given, elsewhere https), or an Emby Connect code
  (`opEmbyPin`, `opEmbyPinCheck`, `opEmbyJoin`).
- Continue Watching is Resume, then next up (`msEmbyGoing`). The intro is a pair of chapters
  (`msEmbyIntro`). It cannot sort by rating the way the app does, so that sort goes last (`msEmbySort`).
- Search results are matched again here; the server's search is not trusted to be exact.

## 14. Jellyfin

- Root is the address itself; one `Authorization: MediaBrowser ...` header with the token in it
  (`msJellyfinHeaders`). Newer versions refuse the X-Emby headers, so never send them.
- Paths for user items and marks differ (`msUserPath`, `msMarkPath`). A transcode needs a media source id
  (`msJellyfinSource`). The intro comes from media segments (`msJellyfinIntro`).
- Quick Connect shows a code and asks until it is approved (`jellyfinNewCode`, `opJellyfinCodeCheck`). A
  server ends an earlier sign-in with the same device id, so each sign-in makes a new one
  (`jellyfinDevice`).

## 15. Security

- Tokens go in headers. One exception exists: a Roku `Poster` asks for its own picture, so Plex art
  addresses carry the token (`msPlexPoster`, `msPlexStill`), and watchlist and hidden entries store
  such an address. Do not add another, and never print or copy an image address. Emby and Jellyfin art needs none.
- The registry is not encrypted by the app. Never store a password: it is sent once, the task that
  carried it is dropped, and the keyboard hides it.
- A request server address on the internet must be https (`opSeerrSignIn`, `msIsLocalHost`); a password
  or token is not sent there in the clear.
- Log lines start with "AerioTV media:" and hold a kind, a route word, counts, a status or times. Never a
  token, address, account name or a server's error text.
- Playlist artwork headers hold the playlist's API key and belong only to the playlist's own host.

## 16. Tests

- `npm run test:media` runs the media suites in a BrightScript interpreter, then the coverage gate, the
  lint and the check of this guidance. `npm run verify` is the full gate of the repository.
- `scripts/media-server-files.mjs` lists the files held to the gate and lint. `components/MediaHub.brs`,
  `components/MediaHubCategories.brs`, `components/MediaHubTitle.brs`, `components/MediaPlayer.brs` and
  `components/MediaReadyWatcher.brs` are not in it: a change there needs a test because you add one, not
  because a script asks.
- No suite draws anything, takes a key press on a device or plays video. The media-server-mocks skill
  explains the fakes and fixtures.

## 17. Known limits

Read in the code. Do not copy these patterns, and correct this list when one is fixed.

- `opTitle` takes a Plex movie that did not answer for one Plex no longer has, so its page loses the
  play button and can offer a request. The Emby and Jellyfin half asks `serverSilent` first. The title
  page has no text for a server that is off; opening it again asks again.
- `onPlaylistPlexState` checks the title but not the profile, and its task carries no session tag. The
  first-run step's tasks (`runMediaSetupTask`) carry none either.
- `components/MediaPlayer.brs` starts each Plex transcode under a new session id and never tells Plex to
  end it. Emby and Jellyfin streams are ended (`endStream`).
- `msStoreWrite` replaces the whole state. Two threads writing at once can lose one change; keep writes
  few, and write only the fields that changed, from a fresh read.
- A title picked in the guide's search (`onUnifiedSearchVodSelection`) is lost when a server is signed in:
  `openVodLibrary` opens For You instead of the title.
- `msPlexCopy` takes the same name for a match when one side has no year, even if both have TMDB ids and
  they differ.
- Hidden titles have no bound in the registry (`msHiddenToggle`).
- For You with a server signed in but not answering, and nothing shown before, says "Nothing to show
  yet. Connect Plex or a request server in AerioTV Settings."
