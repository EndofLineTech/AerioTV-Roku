---
paths:
  - "source/DispatcharrSync*.brs"
  - "components/DispatcharrSync*"
  - "components/ProfileSync*.brs"
  - "source/UserProfile{Store,Model,ManagementPolicy,Add}.brs"
---
# Dispatcharr Sync
Start a change with the sync-change skill. `docs/DISPATCHARR-SYNC-MAPPING.md` lists the wire categories.

- This app writes one category, `profiles`. Everything else goes back exactly as it came, unknown keys
  included.
- One key per user holds the data of all devices. Read it again right before each write, and merge.
- Never pass wire data through `copyJson` or plain `ParseJson`: large numbers and doubles change. Use
  `ParseJson` with the option "d", `strictJsonEncode`, and `dispatcharrSyncWireEqual` to compare.
- Stamps in profile rows are whole seconds. Other categories may hold milliseconds: do not read them as
  seconds.
- A missing, malformed or newer document is three different things. Only a typed `key_not_found` after a good
  list allows a new document. A schema above 3 is read-only here.
- Sync is off until a person turns it on. Off, a child profile or a held address stops both applying and
  writing.
- Never clear `pendingRoster` yourself: only `commitDispatcharrSyncRosterAck` may, after a confirmed write.
- A synced role never grants rights. What the server says about the signed-in user decides.
