---
paths:
  - "source/{DispatcharrHttp,DispatcharrModel,HttpPolicy,HttpTransport,SessionHttp,StrictJson}.brs"
  - "source/{RequestGate,MetadataCache,M3u,Xtream,Xmltv,Diagnostic}*.brs"
  - "source/{ConnectionStoreModel,PreferenceModel,UserProfileStore,TaskSupport}.brs"
  - "components/*Task.*"
---
# Data, network and credentials
- Requests run only in Task nodes. Use `requestJson`, `requestPages` or `httpTransferOnce`; a transfer you
  make yourself must call `requestGateAcquire` first (`docs/REQUEST-GATE.md`).
- Tag a task with `tagTaskForCurrentUser`, stop it with `cancelNetworkTask`, and test its answer with
  `isCurrentTaskEvent`. Without them a late answer lands in the next profile.
- `requestJson` retries a GET once at most. A POST, PUT or DELETE is never repeated: read the server state
  first.
- Only a 401 that `httpDispatcharrKeyRejected` recognizes means a refused key. Any 403 keeps the key.
- Playlist, logo and guide addresses are untrusted. Use `m3uStreamUrl`, `channelLogoUrl`,
  `programArtworkUri`, and send no key to another host.
- The registry is 32 KB for the whole app. `settingsV1` may use 24,000 bytes of it: give any new list a
  bound.
- The metadata cache may vanish at any time. A changed payload shape needs a new cache key, because the next
  version reads what this one wrote.
- Passwords are never stored. No password, key, token or stream address in a log line, cache key or notice.
- Give every new store or request a limit in bytes and rows, and say what happens above it.
