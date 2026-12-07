# FMR data space in the docker-compose demo

The demo's fourth data space, `fmr-test`, keeps its SDMX structures in a [Fusion Metadata Registry (FMR)](https://www.sdmx.io/tools/fmr/) instance, version 12.5.0, instead of an NSI web service. Its data stays in a .Stat data database, loaded by the transfer service and served by the GetData service like the data of the other three spaces. This page describes what was changed in the demo for it, how authentication and authorization work around FMR, and how to upgrade the FMR version. The compose files and variables are listed in the [FMR structure service section of the README](README.md#fmr-structure-service-data-space-fmr-test); loading structures and data, and the differences to an NSI data space, are on the [documentation site](https://sis-cc.gitlab.io/dotstatsuite-documentation/install-docker/docker-compose-fmr/). Work item: [dotstatsuite-quality-assurance#179](https://gitlab.com/sis-cc/.stat-suite/dotstatsuite-quality-assurance/-/work_items/179).

#### Table of Content
- [At a glance](#at-a-glance)
- [What the demo changes for FMR](#what-the-demo-changes-for-fmr)
- [Authentication and authorization](#authentication-and-authorization)
- [Upgrading FMR](#upgrading-fmr)
- [Operating notes](#operating-notes)

---

## At a glance

![Reads are open; writes pass the role mappings of FMR](images/FMRAuthDiagram.svg "Authentication and authorization of the fmr-test data space")

Every token comes from the demo Keycloak and is passed on unchanged until it reaches FMR. Reads go to the public API of FMR, which is open to everyone. Writes go to its secure API, where FMR looks up the role mapped to the token's client; the web UI looks up the role mapped to the user's group instead. The .Stat authorization rules keep applying to data imports and data queries, in the transfer and GetData services, before those services touch FMR.

---

## What the demo changes for FMR

The FMR support of the demo is the branch `179_fmr_demo_single_dataspace`, merged through [merge request 136](https://gitlab.com/sis-cc/.stat-suite/dotstatsuite-docker-compose/-/merge_requests/136). It adds one compose file and touches the existing ones as follows.

| File | Change |
| --- | --- |
| `demo/docker-compose-demo-fmr.yml` (new) | The `fmr-test` service: image `sdmxio/fmr:${FMR_IMAGE_TAG}`, database on the SQL Server of `docker-compose-demo-dotnet.yml` through a JNDI data source, web UI and API published on `FMR_PORT` (83), health check on `/ws/fusion/info/product`. The `install-fmr-test` one-shot: install wizard on the first start, then Keycloak registration, role mappings and CORS settings on every start (see [How the demo configures FMR](#how-the-demo-configures-fmr)). |
| `demo/fmr-config/SDMX_IO/FMR/fmr.properties` (new) | FMR's own properties: the SQL Server JDBC driver, the JNDI name of the data source, `registry.url=${SERVER_URL}` and the two encryption values FMR derives its secret key from. The file is copied into the container at start rather than mounted, because FMR rewrites it on its first start. |
| `demo/fmr-config/tomcat/conf/context.xml` (new) | The JNDI data source of Tomcat, which reads the `FMR_DB_URL`, `FMR_DB_USER` and `FMR_DB_PASSWORD` variables of the service; `CATALINA_OPTS` enables Tomcat's `EnvironmentPropertySource` for that. |
| `demo/docker-compose-demo-dotnet.yml` | Two DbUp one-shots: `dbup-struct-fmr-test` creates the FMR database and its login with the `--fmrDb` option (a `DotStatWriter` role that may create tables, views and control the `dbo` schema, no tables, no DbUp journal), `dbup-data-fmr-test` creates the data database. The transfer service gets the space `SpacesInternal__3` with the public SDMX API of FMR as `SDMXStructureRegistryBaseUrl`, `SDMXStructureRegistryAcceptFormat` `application/vnd.sdmx.structure+json;version=2.0.0`, `SDMXStructureRegistrySendAcceptLanguage` `false` and no structure database; the GetData service gets the matching `DataSpaces__3`, with the same three registry settings. The transfer service waits for both one-shots. |
| `demo/docker-compose-demo-keycloak.yml` | `KC_HOSTNAME` pins the public URL of Keycloak (`http://${KEYCLOAK_HOST}:${KEYCLOAK_PORT}`) and `KC_HOSTNAME_BACKCHANNEL_DYNAMIC` keeps `http://keycloak:8080` working inside the network, so that every token carries the issuer FMR is registered with. |
| `demo/kong-config/kong.json` | `fmr-test` is added to the data, availability and GetData route expressions and to the `ds_lookup` map of the `pre-function` plugin, so that data requests of the space reach the GetData service. A new service `fmr-service` (upstream `fmr-test:8080`) carries the structure routes of the table below. |
| `demo/tenants.json` | The space in the `spaces` of the tenant with `isFMR: true`, the structure media types FMR understands (`application/vnd.sdmx.structure+json;version=1.0.0`, `application/vnd.sdmx.structure+xml;version=2.1`), `supportsReferencePartial: false`, `hasRangeHeader: true`, `supportsPostLongRequests: false`; in the `dlm` scope, and in the `de` scope with a `ds-fmr-test` datasource that is not indexed. |
| `demo/.env` | `FMR_IMAGE_TAG`, `FMR_PORT`, `FMR_ROOT_USER`, `FMR_ROOT_PASSWORD`, `FMR_OIDC_CLIENT_SECRET`, `FMR_ADMIN_GROUP`; the databases `STRUCT_DB_FMR_TEST*` and `DATA_DB_FMR_TEST*`; `KEYCLOAK_HOST` and `HOST` default to `host.docker.internal`, an address that resolves from the browser and from the containers on Docker Desktop (`./start.sh <host>` sets a real host name on Linux). |
| `demo/start.sh`, `demo/stop.sh` | The FMR compose file is started after the .NET services and included in the shutdown. |
| `README.md` | The [FMR structure service](README.md#fmr-structure-service-data-space-fmr-test) section. |

The routes of `fmr-service`, all under `/fmr-test/rest/...`:

| Request through Kong | Forwarded to |
| --- | --- |
| `GET .../rest/data/...`, `.../rest/availableconstraint/...`, `.../rest/v2/data/...`, `.../rest/v2/availability/...` | The GetData service, like the data spaces served by the NSI web service |
| `POST .../rest/structure` | `POST /ws/secure/sdmxapi/rest` of FMR, with `Action: Replace` and `Content-Type: application/xml` added (the structure upload of the DLM) |
| `DELETE .../rest/<type>/<agency>/<id>/<version>` | `DELETE /ws/secure/sdmxapi/rest/<type>/<agency>/<id>/<version>` of FMR |
| `.../rest/v2/<anything else>` | `/sdmx/v2/<anything else>` of FMR (SDMX 3.0 REST API) |
| `.../rest/<anything else>` | `/ws/public/sdmxapi/rest/<anything else>` of FMR (SDMX 2.1 REST API, read only) |
| `/fmr-test/fmr/<path>` | `/<path>` of FMR with a non-empty path: its APIs and the pages of its web UI, a convenience of the demo; the UI root does not match, and the UI pages load their assets from port 83 anyway, so the web UI is used on port 83 |

The .NET images must have the FMR support: the transfer service from the `develop` build 20.0.47 (optional structure database, [transfer work item 910](https://gitlab.com/sis-cc/.stat-suite/dotstatsuite-core-transfer/-/work_items/910), and SDMX-JSON 2.0 structures, [transfer work item 904](https://gitlab.com/sis-cc/.stat-suite/dotstatsuite-core-transfer/-/work_items/904)), the GetData service from 3.1.125 (SDMX-JSON 2.0 structures, [GetData work item 130](https://gitlab.com/sis-cc/.stat-suite/dotstatsuite-core-getdata/-/work_items/130), and the `SDMXStructureRegistrySendAcceptLanguage` setting, [GetData merge request 173](https://gitlab.com/sis-cc/.stat-suite/dotstatsuite-core-getdata/-/merge_requests/173); a build from 3.1.111 works too, as it sends no `Accept-Language` on SDMX-JSON 2.0 and ignores the setting), and a `siscc/dotstatsuite-dbup` image with the `--fmrDb` option ([data-access merge request 622](https://gitlab.com/sis-cc/.stat-suite/dotstatsuite-core-data-access/-/merge_requests/622); until the `develop` image has it, `DBUP_IMAGE_TAG=cff02865`, the image published by the pipeline of that merge request).

---

## Authentication and authorization

The FMR instance accepts two credentials: its own root user with basic authentication, and the bearer tokens of the demo Keycloak realm. Reading structures is open to everyone; writing needs one of the two credentials.

- **Authentication** is shared with the .Stat services: the same Keycloak realm (`demo`) and the same client (`stat-suite`).
- **Authorization** is FMR's own. It does not use the authorization rules of the .Stat authorization service. A bearer token is authorised by the client it was issued to, not by its user.
- **In the demo**, the client `stat-suite` and the Keycloak group `admins` are both mapped to FMR's Administrator role. Every holder of a `stat-suite` token can therefore write any structure of the `fmr-test` data space.

### Components

| Component | Container | Role in authentication and authorization |
| --- | --- | --- |
| Keycloak | `keycloak` | Issues the tokens. Realm `demo`, public client `stat-suite`, group `admins`. Its issuer is pinned to one public address. |
| FMR | `fmr-test` | Validates bearer tokens against the realm and applies its own role mappings. Keeps a root user for basic authentication. |
| Install one-shot | `install-fmr-test` | Configures FMR at every start: root user, Keycloak registration, role mappings, CORS. |
| Kong | `kong` | Routes `/fmr-test/rest/...` to FMR's public or secure API. Passes the `Authorization` header through unchanged; it checks nothing. |
| Transfer service | `transfer` | Validates the caller's token itself, then forwards it to FMR's public API when it reads structures. |
| GetData service | `get-data` | Same as the transfer service, for data and availability queries. |
| DLM, Data Explorer | `data-lifecycle-manager`, `data-explorer` | Sign the user in to Keycloak and send the token to Kong and to the transfer service. |
| Authorization service | `auth-service` | Holds the .Stat authorization rules. Used by the transfer and GetData services; never asked by FMR. |

### How FMR knows a caller

| Credential | Where it works | How FMR checks it |
| --- | --- | --- |
| Root user, basic authentication (`FMR_ROOT_USER` / `FMR_ROOT_PASSWORD` of `.env`) | API and web UI | Against the root account stored in the FMR database. Always available, with or without Keycloak. |
| Bearer token of the realm | API | Signature, expiry and issuer. The issuer must equal the registered one exactly. The audience is not checked. |
| Keycloak sign-in in the browser | Web UI | Authorization code flow with the client `stat-suite`, started at `/oauth2/authorization/fmr-oidc`. |

Three behaviours matter in practice:

- **Without the Keycloak registration, any bearer token gets a 500.** FMR answers `OIDC is not enabled` to every request that carries an `Authorization: Bearer` header, on the public API too. The transfer and GetData services always forward the caller's token, so the registration is mandatory.
- **A token of another issuer gets a 401.** The .Stat services run with issuer validation off; FMR enforces it. This is why the demo pins the public address of Keycloak.
- **No header is fine on the public API.** An anonymous request is not authenticated at all and is served.

### What FMR allows

FMR decides from the path first, then from its role mappings.

| Path | Anonymous | Bearer token | Root user |
| --- | --- | --- | --- |
| Public API, read (`/ws/public/sdmxapi/rest/...`, `/sdmx/v2/...`) | Allowed | Allowed (token still validated) | Allowed |
| Secure API (`/ws/secure/...`: structure upload, delete, settings) | 401 | Allowed if the token's client is mapped to a role | Allowed |
| Web UI, read pages | Allowed | Not used | Allowed |
| Web UI, edit and admin pages | Refused | Signed-in user: allowed if one of their groups is mapped to a role | Allowed |

The API and the web UI read different claims of the same Keycloak identity:

- **API calls are authorised per application.** FMR treats every bearer token as a machine token of the client named in its `azp` claim. It ignores the user and the `groups` claim. The demo maps `stat-suite` to Administrator.
- **The web UI is authorised per group.** After a browser sign-in FMR applies the `groups` claim. The demo maps `admins` to Administrator (`FMR_ADMIN_GROUP` of `.env`). A signed-in user without a mapped group is read-only.
- **A role is Administrator or a list of agencies.** The agency form limits write rights to the structures of those agencies. Mappings are edited in FMR under Settings > Security > Role Mappings, or with `POST /ws/secure/settings/security/roleMappings`.

An anonymous `POST` to a public API path other than its root answers 200 with an empty body and stores nothing. A client that reads only the status code would take it for a successful upload.

### Request flows

Every flow starts with a token the user got from Keycloak, except the anonymous read and the root user.

| Flow | Path through the demo | What FMR receives | Decided by |
| --- | --- | --- | --- |
| DLM lists or opens structures | Browser to Kong `/fmr-test/rest/...`, to FMR's public API | The user's token | Open to everyone; the token is only validated |
| DLM uploads a structure | Browser `POST /fmr-test/rest/structure/` to Kong, rewritten to FMR's secure API with `Action: Replace` | The user's token | Role mapping of the client `stat-suite` |
| DLM deletes a structure | Browser `DELETE /fmr-test/rest/<type>/<agency>/<id>/<version>` to Kong, rewritten to the secure API | The user's token | Role mapping of the client `stat-suite` |
| Data import | Browser or API client to the transfer service, which reads the structure from FMR's public API | The caller's token, forwarded | The .Stat authorization rules in the transfer service; FMR only validates the token |
| Data or availability query | Client to Kong, to the GetData service, which reads the structure from FMR's public API | The caller's token, forwarded, or none | The .Stat authorization rules in the GetData service |
| Anonymous structure read | Client to Kong, to FMR's public API | No credential | Open to everyone |
| Administration | Browser or script to FMR on port 83 | Root user, or a Keycloak sign-in | Root, or the role mapping of the user's group |

### How the demo configures FMR

Nothing is configured by hand: the `install-fmr-test` one-shot of `docker-compose-demo-fmr.yml` calls FMR's settings API with the root user at every start. Each step can be repeated safely.

1. **Install.** If `/` redirects to `install.html` (an empty FMR database), it does the job of the install wizard: `POST /ws/secure/settings/saveRootSecuritySettings` creates the root user of `.env` and `POST /ws/secure/settings/completeInstall` marks FMR installed.
2. **Keycloak registration.** `POST /ws/secure/settings/security/authservice` sets FMR's authentication service to OIDC with the issuer `http://<KEYCLOAK_HOST>:<KEYCLOAK_PORT>/realms/<KEYCLOAK_REALM>`, the client `KEYCLOAK_CLIENT_ID`, the client secret `FMR_OIDC_CLIENT_SECRET` (empty for the public client of the demo) and `groups` as the group claim. FMR reads the signing keys of Keycloak at the issuer address.
3. **Client mapping.** `POST /ws/secure/settings/security/roleMappings` maps the client id `stat-suite` to Administrator, for bearer tokens on the API.
4. **Group mapping.** The same call maps the group `FMR_ADMIN_GROUP` (`admins`) to Administrator, for users who sign in to the web UI.
5. **CORS.** `DELETE /ws/secure/settings/cors/settings` with the new list replaces FMR's wildcard CORS answer with explicit headers and methods. Browsers refuse `Access-Control-Allow-Headers: *` for a request that carries an `Authorization` header, which stopped the DLM's uploads at the preflight.

### Differences from the .Stat services

| Topic | .Stat services (transfer, GetData) | FMR in the demo |
| --- | --- | --- |
| Who decides write rights on structures | Authorization rules per user or group, per data space and artefact | FMR role mappings: Administrator or a list of agencies |
| Unit a bearer token is authorised by | The user and their groups | The client the token was issued to (`azp`) |
| Anonymous read | Needs `allowAnonymous` and a rule for everyone | Always open on the public API; no switch |
| Token issuer | Not validated (`auth__validateIssuer=false`) | Must match the registered issuer exactly |
| Token audience | Validated | Not validated |
| Bearer token while authentication is not configured | Ignored | 500 on every request |

Known limits of the demo setup:

- **Write access is all or nothing per client.** Any user who can get a `stat-suite` token can upload and delete every structure of `fmr-test`, whatever their groups or their .Stat permissions. Mapping the client to agencies narrows it by agency, still not by user.
- **Permissions set in the DLM do not reach FMR.** The DLM manages the rules of the authorization service, which FMR never asks.
- **The web UI cannot be switched off.** FMR 12.5.0 has no setting for it, and anonymous visitors can read it. The demo exposes it on port 83 (through the `/fmr-test/fmr/<path>` route of Kong only its sub-pages answer, not its root, and they load their assets from port 83); a public deployment publishes neither and routes only the structure reads.
- **Demo credentials are public.** The root user and password are the defaults of `.env`, and the encryption values of `fmr.properties` are committed. Both must change outside a demo.

---

## Upgrading FMR

`FMR_IMAGE_TAG` in `demo/.env` names the version of the `sdmxio/fmr` image. FMR upgrades its own database on the first start of a newer version, with no step of the demo involved; take a backup of the FMR database first. The step from 12.4.x to 12.5.0 aggregates the cross-reference history table `sdmx_xs` into a new `sdmx_xs_3` table (the log shows `1 upgrades required`, `Upgrade to version 12.4.4` and `Cross reference store v3 migrated`) and keeps the old table, so a rollback to 12.4.x is possible as long as no structure changed under 12.5.0. The installed version is the `installed.version` row of the `settings_general` table. Release notes: [GitHub releases of FMR](https://github.com/bis-medit-sdmxio/fmr/releases), [changelog](https://fmrwiki.sdmx.io/12.5.0/reference/changelogs/ChangelogFMR/), [migration guide](https://fmrwiki.sdmx.io/12.5.0/reference/migration/12.5.x/).

---

## Operating notes

- **Structure caches live in the FMR process.** They are refreshed by FMR's own writes only. After a change made directly in the database, or by another FMR instance on the same database, `POST /ws/secure/admin/refresh` (root user) rebuilds them.
- **Agencies first.** FMR accepts a structure only when its agency exists in its agency-scheme hierarchy; upload an agency-scheme file before the other structures. The error FMR returns names the missing agency.
- **Structure media types.** FMR serves SDMX-JSON 1.0.0 and 2.0.0 and SDMX-ML 2.1 and 3.0, with the three-part version in the `Accept` header (`version=1.0.0`, not `1.0`). The .NET services read SDMX-JSON 2.0.0.
- **No `Accept-Language` on structure requests.** FMR answers every language of an artefact when the header is absent, the best-matching language only for a language list, and HTTP 500 for the full ISO 639-1 list that the .NET services send to the NSI web service by default (observed with FMR 12.5.0). Both services therefore set `SDMXStructureRegistrySendAcceptLanguage` to `false` for the space. Without it, GetData 3.1.125 or later answers 502 (`The SDMX structure registry answered with HTTP 500`) for a dataflow whose `HIER_CONTEXT` annotation makes it fetch a hierarchical codelist, and for a data structure linked to a metadata structure.
