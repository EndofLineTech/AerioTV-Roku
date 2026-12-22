---
name: sync-change
description: Take a change to Dispatcharr Sync in the Roku app from idea to a safe state - adding a field to a profile row, a new synced category or setting, merging, tombstones, the write schedule, or reading data another app wrote. Covers what this app owns, older apps, value types, saved data read later, the schema shared with the Android and Apple apps, and which tests prove it. Use before changing any DispatcharrSync or ProfileSync file, or a synced profile field.
---
# Change something that is synced

One document per user sits on the server, and every device and every app version of that user reads and
writes it. A mistake here damages data on devices you never see.

## 1. Know what exists
- Only the category `profiles` is written here. The rest is described in `source/DispatcharrSyncMapping.brs`,
  and that is a description, not an adapter: nothing reads or writes favorites, progress or settings through
  it. Android and Apple may write them, so the data is real.
- Read, then write, is one pass in `DispatcharrSyncWriteTask`: who am I, list of keys, the document, one PUT.
  Every step checks again that profile, connection, key and saved roster are still those of the start.
- `docs/DISPATCHARR-SYNC-WRITER.md` is a history. Its early parts say "not enabled"; the writer is enabled
  now (`userProfileReleaseFeaturesReady`), and still needs the person's own On.
- The schema belongs to all apps. It is the file DispatcharrSyncSchema.md in the docs folder of the Android
  and Apple repositories, not here. Read it before you invent a name, a unit or a position.

## 2. Decide first
1. Does it need syncing? Something about this device, its network or its remote does not. A credential never
   does.
2. Who owns it: a new category, a setting in a lane, or a field of a profile row? A new category or setting
   needs an agreed schema, and work in the other apps. Raise it before you write code.
3. What does an older app do with it? It must keep it and carry on. If it would drop or misread the value,
   stop: that is a schema change.
4. What does this app do when it is missing, of the wrong type, or from a newer app?

## 3. Rules that keep old and new apps safe
- A profile row is an array, read by position: user id, username, name, PIN type, hash, salt, role, stamp,
  avatar, order. Never insert, remove or reuse a position. New values go at the end, and the tail of a row is
  copied as it was (`dispatcharrSyncProfilesWritePlan`).
- Do not raise the schema version for an addition. A version above 3 makes this app stop writing, and
  installed versions stay that way until they are updated (`dispatcharrSyncEnvelopeRead`).
- One bad required value in one row refuses the whole roster. One malformed category, even one this app does
  not own, stops the write. Both are on purpose: never "repair" another app's data.
- Limits: 25 rows on the wire, 4 profiles on this Roku. Never cut the shared list to the local limit.
- Size: `dispatcharrSyncWriteBudget` uses the limits the server gives. Too big stays pending. Never trim to
  fit.
- Legacy keys are read as a sign that a migration is due, and never written or deleted.

## 4. Types
| Value | Trap | Use |
|---|---|---|
| Whole number | Several type names; a float such as 5.0 is not a user id | `dispatcharrSyncInteger`, `dispatcharrSyncRosterInt32` |
| Text | "String" and "roString" | `dispatcharrSyncRosterString` |
| True or false | Another app may send 1 or "true" | `userProfileBoolean`, and refuse anything else |
| Times | Row stamps in seconds; categories in ISO text; others may hold milliseconds | `dispatcharrSyncIsoEpoch` |
| Key names | A literal object can lowercase keys, so `settingsV1` once became `settingsv1` | `obj["exactName"] = value` |
| Whole document | Copying through text changes doubles and large numbers | `strictJsonEncode`, `dispatcharrSyncWireEqual` |

## 5. Merging and removal
- The newer row wins, by its stamp. Look at `dispatcharrSyncMergeProfile` for the exceptions: a name or
  avatar the person has not chosen here, and a row that lost its name and avatar elsewhere, repaired when its
  stamp is at most 10 minutes after ours.
- Reading must not look like editing. Keep the stamp of an imported row; set a new stamp and `pendingRoster`
  only for a person's own change (`source/UserProfileManagementPolicy.brs`).
- A removal is a tombstone with a time, kept 90 days. A newer row brings the user back. The default profile
  is never removed. Removing on this Roku with Undo is local and leaves no tombstone.
- Broken PIN data of a known type means "keep the PIN". A new PIN type needs all apps to agree before anyone
  writes it. A synced role cannot raise rights.
- If a new field can be edited here, add it to `dispatcharrSyncRosterIntentDigest`. Otherwise an edit during
  a write is not noticed, and a write refused for size is not tried again.

## 6. Saved now, read later
Walk through each of these for your field:
- written by this version and read by the previous one, after a rollback;
- saved while offline or with sync Off, then sent a week later against a newer server copy;
- saved for a profile, then the person switches profile or server address (`addressHeld` pauses everything);
- the write reached the server, but the answer was lost: the next pass must find nothing to do;
- edited here while the write was on its way: `commitDispatcharrSyncRosterAck` must keep the new edit
  pending.

## 7. Prove it
| You changed | Suites |
|---|---|
| Reading or row format | DispatcharrSyncEnvelope, DispatcharrSyncRoster, DispatcharrSyncReadTask |
| Merging, removal | DispatcharrSyncMerge, DispatcharrSyncPullStore, DispatcharrSyncSwitchRoster, DispatcharrSyncSwitchRosterStore |
| Writing | DispatcharrSyncRosterWrite, DispatcharrSyncWriteBody, DispatcharrSyncWriteTask, DispatcharrSyncAckStore |
| Timing, retries, status text | DispatcharrSyncSchedule, DispatcharrSyncPolicy, DispatcharrSyncSettingsStore |
| Lanes, limits, key names | DispatcharrSyncMapping, DispatcharrSyncKey |

Write these cases first: field missing, wrong type, unknown extra data before and after yours, an older app's
row, a newer app's row, and a second write that must change nothing. The verify skill has the commands.

The off-device interpreter lowercases JSON keys and has no exact number parser. So exact key names and
doubles are proven only on a Roku; say "not proven" when that was not done. Never test against someone's real
account: use the fakes in DispatcharrSyncWriteTask.

## 8. The other apps
State in the PR what Android and Apple must do: nothing, read it, or write it, and that an older version of
each keeps the value. Reading the schema is not proof. If no named version of the other app was tried, say
so.
