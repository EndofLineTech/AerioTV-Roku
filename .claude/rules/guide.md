---
paths:
  - "source/{Guide,NowNext,Xmltv,ProgramSearch,Reminder}*.brs"
  - "components/{Guide,Mapping,ProgramDetail,ProgramSearch,Xmltv,LogoCache,LogoCleanup}*"
  - "components/{ChannelBrowser,GroupNavigator}.*"
---
# Live TV guide
- `GuideView` runs on the render thread and only draws. Loading and parsing belong in `GuideTask`,
  `MappingTask` and `LogoCacheTask`, one guide window at a time.
- A channel is its `uuid`. Names, numbers and `tvgId` are not identities, and several channels can share one.
- Programs match by `uuid` first, then `epgKey`. `GuideTask` drops rows that are not in `allowedKeys`, so a
  wrong key loses programs at load time; drawing again cannot bring them back.
- Guide times are whole seconds in an Integer. `Val` and any Float round today's times by up to 64 seconds.
- Memory is bounded on purpose: 3 windows, 11 row nodes, 24,000 programs a window. Preloading the whole guide
  was measured and turned down (`docs/FULL-GUIDE-CACHE-FEASIBILITY-0.3.100.md`).
- XMLTV is read from a file in small slices. Do not load the text whole or build one XML tree of it.
- Program artwork addresses are not written to the cache (`metadataCacheGuidePayload`).
- A refresh, a loaded logo or a timer must not move focus or the selected cell. Keep the selection by `uuid`.
- A failed window, mapping or logo is an honest state with its own text. Do not show it as "no programs".
