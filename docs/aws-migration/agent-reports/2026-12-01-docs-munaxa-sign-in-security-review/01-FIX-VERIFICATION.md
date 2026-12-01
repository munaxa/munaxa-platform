# Fix verification: L-1, L-2, L-3 (1 Dec 2026)

The authoring thread fixed all three Lows the same morning. Checked by reading the commits:

| Finding | Commit | Verified |
|---|---|---|
| L-1 `*` Docs client | munaxa-platform#274 `74a62c1`/`4fe5a48` | The `docs_munaxa_sign_in` validation now also requires `c.organisation != "*"` for the named client; the error message says so. Docs still does not read `org`, but a single-organisation client is now enforced at plan time. Closed. |
| L-2 repoint keeps links, unaudited | munaxa-docs#198 `2cae7e9` | `ensureMunaxa` returns `CREATED`/`REPOINTED`/`RESTORED`; on another issuer or client it nulls `identityProviderId`/`externalId` of users on that row in the same transaction; any change writes `IDENTITY_PROVIDER_CHANGED` with `by: MUNAXA_SIGN_IN_CONFIGURATION`, the before state and no secret. Integration test added. Unlinked people relink only by a verified address, administrators still need `acr: mfa`. Closed. |
| L-3 no rate limit | munaxa-docs#198 `2cae7e9` | New `auth.federation` rule, 30 per 5 min per IP, credential-sensitive, on `GET /auth/federation` and `POST /auth/federation/callback`. Closed. |

Updated verdict: no open findings above Info.
