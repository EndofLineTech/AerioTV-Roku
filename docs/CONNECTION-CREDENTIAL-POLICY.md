# Credential policy for Roku connections (ah5.2)

The Product Owner chose **Remember API key on by default for new Dispatcharr
connections** (2026-10-01), while retaining an explicit per-connection Off
choice for session-only use. Existing connections retain their saved choice;
the new default does not change them. After dashboard username/password sign-in,
only the verified account's Dispatcharr API key is remembered, never the password.
Roku's app registry is a small persistent store, not Apple's
Keychain or an encrypted credential vault. Anyone with access to the signed-in
device can use a remembered account. Clearing Remember removes that connection's
saved key; Forget removes its saved key and account-scoped preferences.

Dashboard passwords and provider passwords supplied to Dispatcharr are **never
persisted on the Roku**. A dashboard password is sent once to the configured Dispatcharr origin
to obtain the signed-in account's API key, then cleared from the Scene and Task.
Provider credentials entered by an authorized administrator for a Dispatcharr
import are sent once to that same existing server. Dispatcharr owns its provider
configuration and proxy; the Roku retains only bounded non-secret connection
metadata and, if chosen, its own Dispatcharr API key. Dispatcharr 0.31 returns
stored M3U-account passwords in **admin** list responses; the Roku Task must
whitelist non-secret fields and discard those response values before publishing
to the Scene. Those Dispatcharr-import secrets are not copied to the saved
connection roster or public evidence.

The approved **direct Xtream connection** supports a per-connection Remember
choice, on by default. After successful verification, XC credentials are saved
in a separate, slot-scoped Roku app registry entry bound to the configured
server URL. They are not part of `connectionsV1`, preference data or metadata
cache, and are never printed. The app registry is not encrypted, so anyone with
access to the signed-in Roku can use remembered credentials. Turning Remember
off, changing the server URL or forgetting the connection removes the saved
credentials. With Remember off, credentials stay in memory for only the current
session. Send them only to the explicit Xtream origin. Direct M3U/XMLTV URLs saved in a connection cannot
contain userinfo or query parameters; signed private URLs need a different
session-only design before support can be claimed.

When an API key expires or is revoked, the Roku will stop using it and show
explicit re-login. There is no automatic dashboard password replay and no
assumed long-lived refresh token. A changed authenticated user identity requires
reconnection before account preferences, guides or media are restored. Local/WAN
address switching must verify the **same Dispatcharr account** before sending
the key to an alternate configured origin; never follow credential-bearing
pagination/media URLs to unrelated hosts. Native network and account-switch
tests are tracked by the remaining ah5 stories.

This keeps session-only use available and does not claim equivalence to iCloud
Keychain. See [Roku file-system storage limits](https://developer.roku.com/dev/docs/file-system.md)
for the app registry's 32-KiB maximum.
