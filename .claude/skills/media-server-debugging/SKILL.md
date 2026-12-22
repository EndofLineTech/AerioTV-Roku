---
name: media-server-debugging
description: Find the cause of a media server fault in the Roku app from what a person sees - missing or doubled titles, a title paired with the wrong film, titles of another tab, missing posters, wrong resume place or episode, watched marks that do not move, a sign-in lost or shown on the wrong profile, setup that does not arrive from another device, playback errors, a transcode that never ends, a wrong request button, slow or empty rows. Use before changing code for any Plex, Emby, Jellyfin or request server bug report.
---
# Debug a media server fault

Do not guess, and do not blame the server. Prove the cause with a failing test or a log line, then fix it
with the media-server-change skill. First read `docs/MEDIA-SERVERS.md` section 17: it may be a known limit.

## 1. Pin it down
Which servers are signed in; is the title in the playlist, on a server or both; does the server answer
right now; which profile, and does it have its own sign-in; was anything done on another device. The
smallest mix that fails (one server alone, the playlist alone) names the layer.

## 2. From what is seen to the code
| Seen | Usual causes | Look at | Prove it with |
|---|---|---|---|
| Server titles missing | Library switched off in settings; server silent; list cut at its bound; title filtered or hidden | `msSectionsOn`, `msEmbyViewsOn`, `noteSilent`, `takeBatch`, `msWithoutHidden` | `MediaServerTaskBrowse`, `MediaServerEmbyLibrary` |
| Same title twice | No TMDB id on one side; year missing or off; two keys for one card | `msMatch`, `msCleanTitle`, `msCardsTogether`, `mergeCards` | A case in `title-match-cases.json` |
| Wrong film plays, or a badge on a title the server lacks | Two names cleaned to the same text (a short first word taken for a prefix); a name match despite different ids | `msStripPrefix`, `msCleanTitle`, `msMatch`, `msPlexCopy` | `MediaServerPrimitives`, a case in `title-match-cases.json` |
| Playlist title lacks its server badge | Not looked up yet (120 a refresh); a miss is remembered 30 minutes; index not built | `markPlaylist`, `msMatchCacheLook`, `linkCopies`, `opXtreamIndex` | `MediaServerTaskBrowse` |
| Posters missing | Stored address of an old server address or token; server off; playlist headers not sent | `msWatchEntry`, `msHiddenEntry`, `msPlexPoster`, `cardNode`, `showCard` | The card's `poster` in a test, never printed |
| Play button gone, or Request offered for a title the server has | "No answer" taken for "has none" | `opTitle`, `embyTitleRest`, `serverSilent` | Leave the route out: the fake answers status 0 |
| Wrong resume place | Copies of different length; older side won; seconds, ticks, milliseconds | `msSameLength`, `msStartAt`, `msPlexMarkPatch`, `msEmbySeconds` | `MediaServerWatch`, `MediaServerPlaylistCopy` |
| Buttons, strip and Continue Watching name different episodes | One of them picks for itself | `placeButtons`, `msShowNext`, `msPageEpisode`, `goingOnce` | `MediaServerPlaylistCopy`, `MediaServerSeveral` |
| Watched mark or place does not reach a server | Sharing is off; no TMDB agreement; report held; older than what the server saw | `playlistPlexProgress`, `otherCopies`, `msPendingStale`, `flushPlexReports` | `MediaServerReports`, `MediaServerNavigation` |
| Server's place does not reach the playlist | Playlist copy not found; profile changed; sharing off | `onServerProgress`, `opPlaylistCopy`, `onServerPlayed` | `MediaServerHubPlay` |
| Title comes back to Continue Watching | Local hiding keyed by another copy, or played again | `msGoingHide`, `msGoingVisible` | `MediaServerSeveral` |
| Signed out by itself, or another profile's titles | Owner not set before the store was read; old change adopted; late answer used | `msStoreOwner`, `msPinOwner`, `opAdoptAccount`, `profilePlexIsNews` | `MediaServerStore`: ask as A, switch to B, let A's answer land |
| One person's watching shows on the next person's account | A sign-in replaced without letting go of what was held; a late answer held it again | `msLetGo`, `msStillSignedIn`, `tellCopies`, `sendPlexReport` | `MediaServerReports`: `signOutTests` |
| Setup does not arrive | Dispatcharr Sync off here; not a Dispatcharr playlist; child role; value of an unexpected type; older than a sign-out here | `adoptProfileSignIn`, `msSyncedSetup` | A case in `sync-cases.json` |
| "Would not play this title" | Direct play failed, then the transcode did too: access, library share, format | `onState` in `components/MediaPlayer.brs`, `msEmbyStream`, `msJellyfinSource` | `MediaServerEmby`, `MediaServerJellyfin` for the address |
| Server still transcodes after the player closed | A stop not sent or sent before the start | `reportSteps`, `endStream`, `tellInOrder`; Plex: `endPlexStream`, `opEndTranscode` | `MediaServerReports` |
| Request button wrong, or asks to sign in again | Session ended; request server set up for another kind; status of 4K read as HD | `seerr`, `seerrSessionGone`, `seerrServerType`, `msSeerrStatus`, `msRequestLabel` | `MediaServerTask` |
| Rows slow, or the screen stalls | Reads one after another; a silent server asked again; work on the render thread | `askTogether`, `serverAway`, `runTask` | `tBatches` and `tRequests` of the fake network |
| Another tab's titles or search results in Library, or For You left half filled | An older task still current because the screen was drawn from memory; partial rows counted as read | `showLibrary`, `onList`, `stopTask`, `askForHome` | `MediaServerHubReads` |
| Rows empty | Child profile; no server; answer dropped as stale | `mediaHubAllowed`, `slotFor`, `msKeepSilentRows` | `MediaServerHubReads` |

## 3. Logs
Roku prints to a debug console on the device in developer mode. Reading it needs the maintainer's leave to
use that Roku (`docs/NATIVE-DEVICE-WORKFLOW.md`). If a person can send a console capture, ask for the lines
that start with "AerioTV media:" only. Useful ones:

- "plex server ... by ...", "request server at home address": which route was picked.
- "for you playlist 14 of 40 in 900 ms (12 remembered)": badges found, and time taken.
- "watch state not sent to ...; kept for later" and "sent 3 held Plex reports": held reports.
- "playlist playback not in Plex": no copy was found for the title playing.
- "playlist title takes ...'s newer watch state": a server's place replaced this Roku's.
- "playlist search '...' failed": holds what the person typed; cut it before sharing.

A capture can hold server names, titles and, from other parts of the app or the system, addresses with
tokens. Read each line before it goes into an issue, PR or commit, and never attach a whole capture. A log
line you add holds a kind, a count, a status or a time. Remove debug lines before the PR.

## 4. Reproduce it here
No real server is needed (media-server-mocks skill). In a suite: put the smallest home in the store, route the
answers, run the op, look at the result and `tRequests`. Useful moves:
- a server that is off: no route (status 0); one in trouble: status 500; an ended sign-in: 401 or 403;
- a late answer: keep the task's node, change `m.accountIdentity` or the open title, then call the observer;
- what the real server answers: compare with the fixture and its README. Do not settle it from memory.

If it only happens on a device (focus, pictures, video, memory), say so, and say what to look for there.

## 5. Before you call it fixed
- The new test fails without the fix, for the reason you claim.
- The same mistake is not in the other kinds. Plex often has its own function beside the shared one for Emby
  and Jellyfin: check both.
- It holds with none, one and several servers, one off, and after a profile switch.
- Say whether the Android and Apple apps can have it too.
