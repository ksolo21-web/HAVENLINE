# World 1 account sign-in: client setup

Client code: `HavenlineLevel1/account/`. Design: the W1 Google identity-link backend handoff (run 12). It is not yet committed to this repository.

## What ships

- **Guest first.** Every install signs in anonymously (`POST /auth/v1/signup`) and refreshes its token (`grant_type=refresh_token`). Tokens are kept in an AES-encrypted file in `user://account/`, never in save files or logs. On Android the file key is wrapped by the Android Keystore (`HavenlineSecureStore.java`). Google linking is refused on Android without that key.
- **Link Google** (`AccountSession.begin_link_google`). This uses PKCE link-identity (`GET /auth/v1/user/identities/authorize`, `code_challenge_method=s256`) from the live guest session, opened in the system browser. The session changes only after Auth confirms the same guest UUID with a Google identity. A Google account that is already bound elsewhere returns `conflict` with `keep_guest` and `continue_with_google` as the choices, and the guest stays intact.
- **Continue with Google** (`begin_continue_with_google`) is a separate PKCE sign-in (`GET /auth/v1/authorize`). Its result waits for an explicit `commit_restore()`. A Google user that has no linked guest returns `no_linked_save`, and nothing is created or replaced.
- **Gateway transport** (`account_gateway_client.gd`). This sends real `HTTPRequest` POSTs to `/functions/v1/w1-account-gateway` for `quote_plot_gems`, `confirm_plot_gems`, `confirm_level_complete` and `admit_next_level`. A 401 triggers one refresh and one resend. Network loss, timeouts and 5xx responses map to `retry`, which shows Retry next to Continue offline.
- **Unconfigured builds behave as today.** With no injected config, `create()` returns the original seam (`transport_unavailable`), which leads to the unchanged offline Continue.

## Values the project owner supplies (none are committed)

| Where | Value |
| --- | --- |
| Google Cloud → Credentials | An OAuth client of type **Web application**. Its authorized redirect URI is `https://<project-ref>.supabase.co/auth/v1/callback`. |
| Supabase → Auth → Providers → Google | That Web client's ID and secret. The secret lives only here. |
| Supabase → Auth → Providers | Keep Anonymous sign-ins enabled. Enable **manual identity linking**. |
| Supabase → Auth → URL Configuration → Redirect URLs | The exact return-to-app URI for each environment, with no wildcards. Example: `com.havenline.levelone.pad://auth/callback`. |
| Build env (`build_release_aab.sh`) | `HAVENLINE_SUPABASE_URL`, `HAVENLINE_ANON_KEY` (publishable/anon only; `sb_secret_` and service_role keys are refused), `HAVENLINE_REDIRECT_URI` and `HAVENLINE_GOOGLE_LINK_ENABLED=true`. |
| Optional: Android OAuth client | Package name plus the **SHA-1** of the signing certificate. This is only needed for a later native Credential Manager path, not for the hosted PKCE flow. |
| Optional: verified App Link | An owned https domain serving `/.well-known/assetlinks.json` with the **SHA-256** of the Play app-signing and upload certificates. Use `HAVENLINE_REDIRECT_URI=https://<domain>/auth/callback`, which sets `autoVerify`. |

You can read the certificate fingerprints in Play Console → Test and release → App integrity → App signing, or locally with `keytool -list -v` on the upload keystore. Never paste the keystore password into chat or a file.

## Build wiring

`oauth_android.configure()` runs inside `configure_asset_delivery.py`. It does nothing unless `HAVENLINE_REDIRECT_URI` is set. When the URI is set, it does the following in the private staging copy:

- adds an exported `.HavenlineAuthCallback` activity-alias whose VIEW/BROWSABLE filter matches the exact scheme, host and path
- copies `HavenlineAuthLink.java` and `HavenlineSecureStore.java`
- sets `permissions/internet=true` and adds the `havenline_auth_bridge` feature
- writes `account/account_public.cfg`, which is git-ignored and included by name

`measure_asset_delivery.py` still refuses INTERNET unless the same variable opts in. The direct (non-Gradle) debug APK stays offline and has no deep link.

## Still open (outside this client change)

- Settings → Account buttons and the conflict dialog. These go in the HUD files.
- A server-side "linked player exists" probe and the Play Integrity sign-in admission (design B1).
- Applying the gateway migrations, deploying the Edge function and setting `HAVENLINE_W1_ACCOUNT_GATEWAY=enabled`. Each of these needs the owner's approval.
