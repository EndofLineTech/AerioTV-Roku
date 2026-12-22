---
name: media-server-screens
description: Rules and building blocks for anything people see of the media server feature on Roku - the media hub, the title page, badges, play and request buttons, server names in text, loading, empty and unreachable states, options menus, focus and remote keys, the player and the sign-in steps. Use when adding or changing a screen, row, label, button, message or key that shows or plays a Plex, Emby, Jellyfin or requestable title.
---
# Media server screens

`docs/MEDIA-SERVERS.md` sections 10 and 12 hold the rules; this is how to apply them.

## Before building
- Badges and play buttons that follow the existing rules can be added. Anything else people would notice (a
  row, page, layout, setting, message or key) needs a mockup at 1920x1080 and the maintainer's yes before code.
- See how the hub does the nearest thing already, and how the Android and Apple apps do this one.

## One title page
- Open any title with `openTitle` and a card. The card is a hint: `opTitle` reads the rest. Give it every key
  you have (`ratingKey`, `embyKey`, `jellyfinKey`, `tmdbId`, `playlistId`).
- Something new on the page is added to the result of `opTitle`, then drawn in `components/MediaHubTitle.brs`.
  It must work for a playlist title, a title only a server has, and one nobody has yet.
- A new section joins `layoutTitle` (its place), `titleStops` (up and down reach it) and the list
  `openTitle` hides, or the last title's section shows under the next one.
- Buttons are made in `drawTitleButtons` only. Playlist plays and "Episodes in Playlist" go to the playlist's
  own page through `playlistRequested`; Back comes back to the hub.

## Words
| Text | From |
|---|---|
| "On Plex", "In Playlist", "Emby + Playlist", "Partly on Plex" | `msBadge`, `msPageBadges` |
| "Resume from Plex · 42 min left", "Play S2 E5 from Playlist" | `msPlayLabel` |
| "The media server" in general | `msServerName`: the kind's name with one server, "Media Server" with several |
| The server requests are added to | `msRequestsName` |
| Request button | `msRequestLabel`, shown only when `requestsOn` |
| Status and its note, downloads | `msStatusCard`, `msRequestNote`, `msDownloadTag` |
| First-run step | `msSetupCopy`, `msSetupDoneCopy` |

- With several servers there is one play button for each that has the title, in name order after the
  playlist, all naming the same episode (`msPlayButtons`). Never write a kind as a literal where the title
  may come from another.
- A new badge text gets its color in `msBadgeKind`, with a test. Same words as the Android and Apple apps,
  letter for letter; name a difference in the PR.
- Say what happened and what to do next, as the messages there do. No error codes, no server's own error text.

## States
Each of these exists for every screen that reads a server:
- **Loading**: "Loading..." only while nothing is shown. A repeat read keeps what is on screen (`quietHome`).
- **Empty**: only when every server answered and none has a title.
- **Unreachable**: use the result's `silent`. Rows keep what the server last gave (`msKeepSilentRows`), the
  Library says so (`msLibraryEmpty`), the letter rail names what it could not reach. There is no Retry
  button in this app: say what to press to ask again, and make sure pressing it does ask again.
- **Nothing signed in**: no row, text or request. The hub does not open.
- **A failed action**: the page says so (`msMarkFailed`), and what is drawn goes back to the truth.
- **Child profile**: no hub and no request buttons.

## Focus and remote keys
Everything must work with the arrows, OK, Back and the options key (`*`).
- `onKeyEvent` in `components/MediaHub.brs` decides, then `libraryKey` and `titleKey`. Keys belong to the
  player while it is visible. Return `true` for a key you used.
- Back closes one thing at a time: an open picker, then the page or header, then the tabs, then the hub.
- The options key is the long press of the other apps: card options (`openCardOptions`), an episode or a
  season on the title page. Every menu is `openPicker`; add no second kind of menu.
- On the title page `focusStop` moves between sections and scrolls the body, which Roku will not do itself.
- When content is replaced while it has focus, keep the place: `drawRows` saves the focused item, jumps back
  to it and takes focus again. New content on a grid or row otherwise starts at the first item.
- When the focused control goes away (a button becomes a status, a row empties), give focus to what replaces
  it. A component with no focused child leaves the remote dead except for Back and Home.
- Coming back from a title or the player returns to the poster or button that was left.

## Drawing on a small device
- Rows and grids are one `RowList` or `MarkupGrid` with content; never a node per title.
- Items are reused: `components/MediaCard.brs` must set or clear everything for every card, headers and badge
  included, or the last title's show through.
- Set the drawn size on a `Poster` (`loadWidth`, `loadHeight`) and ask servers for that size.
- Nothing in an item's draw function may read the store, build a list or start a task.

## Prove it
- Suites check text, button order, states and what a key asks for: `tests/MediaServerHubReads.test.brs`,
  `tests/MediaHubSeason.test.brs`, `tests/MediaServerEmbyHub.test.brs`, `tests/MediaHubLibrary.test.brs`.
- They do not draw. Layout, cut-off text, focus rings, scrolling and speed need a real Roku. List each thing
  to look at for whoever has one, and say in the PR that it was not seen on a device. Never offer a picture
  of a mockup as a screenshot.
