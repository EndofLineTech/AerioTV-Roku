---
name: guide-debugging
description: Find the cause of a Live TV guide fault in the Roku app from what a person sees - rows with no programs, programs on the wrong channel or at the wrong time, stale data, wrong channel order, missing favorites or channels, a slow first paint, missing logos, lost focus or a selection that jumps, a guide that says unavailable. Has a symptom table, the log lines and how to prove a cause with the off-device tests. Use before changing guide, mapping or XMLTV code.
---
# Debug a guide fault

First find the layer: lineup, mapping, window load, cache or drawing. Prove it with a test or a log line.

## 1. Pin it down
- Which provider, and does the connection have its own XMLTV address? That changes how programs are matched.
- One channel, one group, or every row. Now only, or also three hours later?
- What does the cell say? "Loading guide...", "Guide unavailable" and "No guide information" have different
  causes (`gapText`). Read the footer too (`updateGuideFooter`).
- Does Refresh guide in the options menu change it? If yes, suspect saved data.

## 2. How programs reach a row
| Connection | A row is matched by |
|---|---|
| Dispatcharr | The channel `uuid`, else the key of its assigned guide entry, else its tvg-id (`guideMappingKey`) |
| Dispatcharr with its own XMLTV address | The channel number first; tvg-id only when there is no number (`externalGuideKey`) |
| M3U, Xtream | tvg-id, same case and spaces. Entities in the feed's id are decoded first; the encoded form is accepted too |

The guide loads one three-hour window at a time (`requestedWindows`): what is on screen, then the next one
over. `GuideTask` keeps only rows whose key is in `allowedKeys`. Channels are drawn before any program
arrives.

## 3. From what is seen to the code
| Seen | Usual causes | Look at | Prove it with |
|---|---|---|---|
| All rows empty, "No guide information" | Keys do not match, so every row was dropped at load | `loadMappings`, `onMappingsLoaded`, `allowedKeys` | GuideMappingFallback, GuideTaskCache |
| One channel empty | No guide assigned; tvg-id differs in case or by a space | `guideMappingKey`, `guideChannelKey` | GuideMappingFallback |
| XMLTV rows empty | Time without a zone; single-quoted channel id; raw gzip file | `xmltvEpoch`, `xmltvHeaderAttribute`, `xmltvFileEncoding` | XmltvModel, one line of the feed |
| Programs of another channel | Two channels share one key; own XMLTV address numbers channels differently | `externalGuideKey` | GuideMappingFallback |
| Times off by up to a minute | A time went through a Float | `xmltvEpoch`, `guideWindowStart` | GuideModel: check the exact second |
| Times off by hours | The feed's offset is wrong, or the Roku's own time zone is | `xmltvEpoch`, `guideEpoch` | XmltvModel |
| "Guide unavailable" | The window failed; tried again after 60 seconds | `onWindowLoaded`, `m.failures` | GuideTaskCache |
| "Guide mappings unavailable" | The mapping request failed; rows with a matching tvg-id still fill | `MappingTask` | MappingTask, MappingDetailModel |
| Old programs after a server change | A window is fresh 5 minutes, then shown up to 10 more as "Cached guide" | `guideCachePut`, `guideCacheHas`, `metadataCacheRead` | GuideModel, MetadataCacheModel |
| "This schedule is too dense" | More than 128 cells in one row | `renderCells` | GuideEmptyState; look for programs of seconds in the feed |
| Wrong channel order | Sort setting; favorites have their own order; recent and collections are never sorted | `organizedChannels`, `channelNumberSortKey` | GuideSettingsModel |
| Channel missing | Its group is hidden, which hides it in Favorites too; not in the server's channel profile | `organizedChannels`, `m.settings.hiddenGroups` | GuideSettingsModel |
| Favorites lost with an M3U list | The channel's id is made from its address, and the address changed | `m3uChannelId`, `guideFavoriteSelection` | M3uModel, GuideFavoriteRetention |
| Channel up in the player goes elsewhere than in the guide | It should not: both use the filtered list | `adjacentPlayingChannel`, `m.filtered` | PlayerLifecycle |
| Slow first programs | Mapping must finish first, then the windows load in turn | `loadVisibleWindows` | Logs below |
| Slow with XMLTV | The whole feed is downloaded and read again for each window | `components/XmltvGuideTask.brs` | Logs, and the size of the feed |
| Logos missing | A failed logo is not asked for again until Refresh guide; file over 2 MiB | `rememberGuideLogoFailures`, `retryFailedGuideLogos` | LogoCache |
| Logos slow | Decoding large source pictures on the device, not the request | `docs/GUIDE-FIRST-PAINT-0.3.91.md` | Needs a Roku |
| Focus lost or on the wrong part | A panel closed without giving focus back; an update took it | `onActive`, `closePicker`, `handleGuideBack`, `guideBackOwner` | GuideInput, GuideRemoteInput |
| OK tunes at once after closing a menu | The release of the same press was used again | `m.pickerWakeKey`, `m.guideTuneOkUuid` | GuideInput |
| Selection jumps after an update | Kept by position, not by `uuid` | `filterLineup`, `selectPlayingChannel` | GuideMenu |
| The guide jumps to now | It follows the clock until the person moves in time | `m.followNow`, `guideResumeAnchor` | GuideSettingsModel |
| Reminder shows as unavailable, and gives no alert | Its program is gone and no showing of the same title starts within an hour; two are equally near; the nearest already has a reminder; or the next window is not loaded yet | `reconcileReminders`, `reminderMovedProgram` | ReminderModel |

## 4. Logs
Printing goes to the developer console, which needs the owner's leave (`docs/NATIVE-DEVICE-WORKFLOW.md`). All
times count from the moment the guide got its lineup, except the first line.

| Line starts with | Means |
|---|---|
| `[startup] authorized lineup ms=` | Sign-in and channels done, with the channel count |
| `[guide-paint] first-grid-ms=` | Channels on screen |
| `[guide-mapping] source= links=` | From cache, details or the full list. Few links means few channels have a guide |
| `[guide-cache] source= resident=` | One window loaded, from the cache or the network, and how many are held |
| `[guide-paint] first-program-ms=` | First program on screen |
| `[guide-logos]` | First logo, visible logos ready, and how many failed |

On a Streaming Stick 4K with 36 channels the notes give about 50 ms for the grid, under a second for the
first program and 3 seconds for all logos. Those are single runs, not limits. Mapping missing from the log
means nothing after it can start.

## 5. Prove it in the harness
- Matching: give `guideMappingKey` a channel and a result, or run `loadWindow` in GuideTaskCache with your
  `allowedKeys` and rows, and look at which survive.
- XMLTV: pass one real `programme` element to `xmltvProgramFragment` with a small window. It returns
  `invalid` for every reason to skip, so test the key, the times and the window one by one. Replace names and
  addresses in the sample first.
- Saved data: write with one lineup and read after changing it. Try a renamed channel, a new address, a
  hidden group, another profile, and a clock two hours later.
- Focus: GuideInput calls the key handler with press and release apart. Always send both.

Real focus, scrolling and speed show only on a Roku.

## 6. Tried before, and turned down
Do not propose these again without a new measurement:
- preloading the whole guide: about 70 MiB of parsed data (`docs/FULL-GUIDE-CACHE-FEASIBILITY-0.3.100.md`);
- keeping every logo (`docs/FULL-LOGO-CACHE-FEASIBILITY-0.3.100.md`), or decoding them smaller;
- colors by program category (`docs/GUIDE-CATEGORY-COLORS-REMOVED-0.3.91.md`);
- the full mapping list for a small lineup: details first was faster (`docs/EPG-DETAIL-FIRST-0.3.98.md`).

Dated notes also give older cache sizes. The current ones are in `source/MetadataCacheStore.brs` and
`components/GuideLogos.brs`.
