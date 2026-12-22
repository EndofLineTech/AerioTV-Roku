---
name: media-server-change
description: Start here for any change or fix to the media server feature of the Roku app (Plex, Emby, Jellyfin, the Seerr request server, server titles in Movies and TV Shows, watch state shared with a server, reading server setup from another device). Takes it from the request to a ready PR - where to look, which layer to change, tests first, checks to run, what they cannot prove, reviews, and what the Android and Apple apps need.
---
# Make a media server change

The rules are in `.claude/rules/media-server.md`, the reasons in `docs/MEDIA-SERVERS.md`. This is the
order of work. `AGENTS.md` and `CLAUDE.md` still hold: issues in beads, a clean worktree, how work is
landed, who may use the Roku. If the person who gave you the task limited what you may do (no push, no
issue tracker), their limit wins.

## 1. Know what is asked
- Say the behavior in one sentence a person using the app would recognize. Then answer: what happens with
  no server, one, several, one that is off, and after a profile switch? Most faults here were one of those
  left unasked.
- Anything people would notice, beyond badges and play buttons that follow the rules, needs a mockup and the
  maintainer's yes before code (media-server-screens skill).
- For a fault, find the cause first (media-server-debugging skill). Do not patch the screen where it shows.
- Work from the branch your change will merge into. While this feature lives on the media server branch, that
  is the branch to cut from, not the default branch, which does not have it.

## 2. Find the place
Read the doc section, then search. `components/MediaServerTask.brs` and `components/MediaHub.brs` are long:
find the function, do not read them whole.

| The change is about | Start in | Doc section |
|---|---|---|
| What Plex or the request server answers or is sent | `source/MediaServerModel.brs`, `components/MediaServerTask.brs` | 2 |
| The same for Emby and Jellyfin | `source/MediaServerEmby.brs`, `source/MediaServerStream.brs`, `components/MediaServerEmbyTask.brs` | 2, 13, 14 |
| Which titles show, twice or missing | `msMatch`, `msCardsTogether`, `opHome`, `opLibrary`, `opLetter` | 7, 8 |
| Place, watched marks, next episode | `source/MediaServerWatch.brs`, `placeButtons`, `components/MediaServerReports.brs` | 9 |
| The title page | `opTitle`, `components/MediaHubTitle.brs`, `source/MediaServerTitle.brs` | 10 |
| Playing, quality, errors | `components/MediaPlayer.brs`, `msEmbyStream` | 9, 13 |
| Requests | `seerr`, `opSeerrSignIn`, `opRequestTitle`, `msRequestLabel` | 6, 12 |
| Sign-in, profiles, stored settings | `source/MediaServerStore.brs`, `components/MediaServerEmbyHub.brs`, `components/MediaServerSetupNavigation.brs` | 6, 7 |
| Setup from other devices | `source/ProfilePlex.brs`, `opAdoptAccount` | 11 |
| Words and badges | `msBadge`, `msPlayLabel`, `msNamesFor` | 12 |
| The playlist's own pages | `components/VodView.brs`, `components/MediaNavigation.brs` | 10 |

## 3. Choose the layer
- A decision (which copy, which episode, which label, is it newer) is a pure function in `source/`, with no
  node and no request, so a test can call it.
- A request goes in the Task, through `plexGet`, `embyGet` or `seerr`, asked together with the others.
- Render thread code draws and hands over, nothing more.
- Fix the lowest layer that is wrong, for every kind. If only one kind needs it, say why in a comment.
- Prefer the function that is there. This feature has one for almost every question (doc sections 3 to 9).

## 4. Test first
Write the failing test before the fix, in the suite for that file (media-server-mocks skill), and see it
fail for the reason you expect. A rule for every mix of servers goes in `tests/MediaServerMixes.test.brs` or
`tests/MediaServerLibraryMixes.test.brs`; one about matching or synced setup in the shared cases files.

## 5. Check
```bash
npm ci                                     # once in a new worktree
node scripts/test.mjs MediaServerWatch     # the suites you touched, while working
npm run test:media                         # all media suites, coverage gate, lint, guidance; a few minutes
npm run check                              # compiler check: catches bad XML and syntax the suites do not load
npm run verify                             # the full gate before pushing code; 20 minutes or more, in the background
```
A long run that was cut off is "not run", never a pass. On Windows, `npm run test:tools` needs a `python3`
on the path; if it has none, say that part was not run.

**What these cannot prove.** The suites run in an interpreter on a computer, with fakes for nodes, network
and registry. They say nothing about focus and remote keys on screen, layout, picture loading, video, real
server timing, memory, speed or a missing `<script>` line. List what a person must try on a real Roku. Use a
Roku only when the maintainer allowed it for this task, following `docs/NATIVE-DEVICE-WORKFLOW.md`, and
never someone's own server or account without their word. Never write "tested on a Roku" otherwise.

## 6. Review
On the finished diff, and answer or fix every finding:
- the media-server-reviewer agent, always, with the base branch;
- the media-server-parity agent, when behavior, wording, synced data or a shared cases file changed.

## 7. The other apps
Android and Apple have the same feature with the same behavior and words. A fault found here is often there
too: check, and say in the PR what each needs. The two shared cases files change in all three repositories.
Devices in one home run different versions, so say what an app without this change does with new data.

## 8. Guidance and PR
- Update `docs/MEDIA-SERVERS.md`, the rule and the skills in the same change when they are now wrong or miss
  something the next person would get wrong. `npm run check:guidance` finds renamed things, not missing ones.
  A limit from doc section 17 that you fixed leaves that list.
- One subject per PR. Say: what a person saw before and sees now; how it was checked, as passed, failed or
  not run; what needs a real Roku; request counts before and after if they changed; what the other apps need.
- No tokens, addresses, account names or real library contents in code, fixtures, screenshots, issues or PR.
