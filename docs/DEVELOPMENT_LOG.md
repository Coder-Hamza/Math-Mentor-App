# Development Log

## Phase 0: Environment & Scaffolding (started 2026-11-10)

### Environment inspection
| Tool | Required | Found | Status |
|---|---|---|---|
| Python | 3.14 | 3.14.4 | OK |
| uv | any | 0.11.7 | OK |
| Git | any | 2.53.0.windows.1 | OK |
| PostgreSQL | local :5432 | 18.4, service `postgresql-x64-18` running, accepting connections | OK, but `bin` is not on PATH |
| Flutter / Dart | stable | not installed | **MISSING** |
| Android SDK / JDK | for Flutter Android builds | not found | **MISSING** |

### Backend dependencies (resolved by `uv sync`)
fastapi 0.156.8 (pinned exactly; the latest release is 0.162.4), sqlalchemy 2.1.8, alembic
1.20.1, pydantic 2.14.3, sympy 1.14.0, google-genai 3.0.0, psycopg 3.3.8, uvicorn 0.54.0,
pytest 9.2.0, httpx 0.28.1, ruff 0.17.4, mypy 2.4.1.

### Done
- Created the full folder structure from the spec.
- Ran `git init` on branch `main`.
- Added `backend/pyproject.toml` (uv, ruff, strict mypy, pytest, and coverage config).
- Added `backend/.env.example`.
- Added a minimal `app/main.py` (`/health` only) and one smoke test, so the gates have
  something to run.
- Wrote `docs/ARCHITECTURE.md`.

### Quality gates
| # | Gate | Result |
|---|---|---|
| 1 | ruff format --check | PASS |
| 2 | ruff check | PASS |
| 3 | mypy app (strict) | PASS |
| 4 | pytest -v | PASS (1 test) |
| 5 | coverage | PASS (100%) |
| 6 | flutter analyze | BLOCKED: Flutter not installed |
| 7 | flutter test | BLOCKED: Flutter not installed |

### Phase 0 completion (2026-11-11)

#### Flutter
- Flutter 3.47.9 (stable), Dart 3.13.7, DevTools 2.60.0, installed at
  `C:\Users\Cloud Primero\flutter`.
- `flutter doctor` results:
  - Passed: Flutter, Windows version, Chrome, connected devices, network resources.
  - Failed: Android toolchain, because the Android SDK was not found.
  - Failed: Visual Studio. This is only needed for Windows desktop builds, which this project
    doesn't target.
- Ran `flutter create --org com.mathmentor --project-name mathmentor --platforms android .`
  in `mobile/`. The package ID is `com.mathmentor.mathmentor`.

#### Final quality gates
| # | Gate | Result |
|---|---|---|
| 1 | ruff format --check | PASS |
| 2 | ruff check | PASS |
| 3 | mypy app (strict) | PASS |
| 4 | pytest -v | PASS (1 test) |
| 5 | coverage | PASS (100%) |
| 6 | flutter analyze | PASS (no issues) |
| 7 | flutter test | PASS (1 test, the default widget smoke test) |

#### Secrets handling
- Real credentials (Gemini key, DB password) live only in `backend/.env`, which is gitignored.
  `.env.example` holds placeholders only.
- Special characters in the DB password (such as `@`) must be URL-encoded in `DATABASE_URL`.

#### Carried into Phase 1
- Install Android Studio (Android SDK and bundled JDK), then run
  `flutter doctor --android-licenses`. This is needed for `flutter run` and APK builds.
- Add `C:\Users\Cloud Primero\flutter\bin` and `C:\Program Files\PostgreSQL\18\bin` to PATH
  for new shells.
- ~~DB login unverified~~ Resolved 2026-11-11: the `mathmentor` role was created, and it owns
  `mathmentor_db` (dev) and `mathmentor_test` (tests). The app connects to both through
  SQLAlchemy/psycopg using `backend/.env`.
- Replace the default counter app and `widget_test.dart` with the MathMentor shell.

**Phase 0 status: COMPLETE.** All 7 gates pass.

---

## Phase 1: Database Models & Core Backend (2026-11-11)

### Models (`app/models/`, SQLAlchemy 2 typed `Mapped[...]`)
| Model | Table | Key constraints |
|---|---|---|
| User | `users` | unique index on `email`; `created_at` uses server default `now()` (timezone-aware); `is_active` server default `true` |
| Unit | `units` | `unit_number` unique; checks that `unit_number > 0` and `page_number > 0` |
| Topic | `topics` | FK to units with ON DELETE CASCADE; unique (`unit_id`, `title`); `difficulty_level` enum |
| Formula | `formulas` | FK to topics with CASCADE; unique (`topic_id`, `name`); `expression` is SymPy syntax |
| PracticeQuestion | `practice_questions` | FK to topics with CASCADE; unique (`topic_id`, `question_text`); `difficulty` and `question_type` enums |
| StudentProgress | `student_progress` | FKs to users and topics with CASCADE; unique (`user_id`, `topic_id`); `score` must be 0–100; `attempts` must be ≥ 0 |

Design notes:
- **Enums:** stored as VARCHAR with a CHECK constraint, not native PG enums, so they are easier to
  migrate. The values are `easy`/`medium`/`hard` and `mcq`/`short`/`long`/`proof`.
- **Constraint names:** a fixed naming convention gives every constraint a predictable name, so
  migrations stay stable.
- **Passwords:** hashed with the standard-library scrypt (`app/core/security.py`), so no extra
  dependency is needed. The hash never appears in a `repr` or in `UserRead`.
- **Settings:** come from `pydantic-settings`, reading `backend/.env`. Secrets are `SecretStr`.

### Schemas (`app/schemas/`)
- **Variants:** each model has Create, Update and Read schemas.
- **Input schemas:** Create and Update reject unknown fields.
- **Read schemas:** frozen and built with `from_attributes`.
- **Users:** emails are lowercased, and passwords must be 8–128 characters.

### Migration
- **Revision:** `f7794967963c` "initial schema", autogenerated. Alembic hooks run Ruff format
  and Ruff fix on every new migration file.
- **Credentials:** `env.py` reads the DB URL from app settings; `alembic.ini` contains no
  credentials.
- **Dev DB:** `alembic upgrade head` was applied to `mathmentor_db` and is at head.

### Seed data (`/syllabus`, loaded by `app/database/seed.py`)
| File | Rows |
|---|---|
| `chapters/units.json` | 12 units, with page numbers matching the spec |
| `topics/topics.json` | 52 topics (3–5 per unit) |
| `formulas/formulas.json` | 72 formulas; 39 are flagged `identity` and verified by SymPy in tests |
| `question_patterns/practice_questions.json` | 36 practice questions (3 per unit) |

- **Validation:** Pydantic checks every file, plus cross-file integrity: no duplicates, no
  dangling references, and every unit has topics.
- **Idempotent:** the seed upserts on natural keys. The first run on the dev DB created
  12/52/72/36 rows; the second run created and updated nothing.
- **Usage:** `uv run python -m app.database.seed`

### Repositories (`app/repositories/`)
- **`BaseRepository`:** generic CRUD with `get`, `get_multi` (paged, max 500), `count`,
  `create`, partial `update`, and `delete`. Repositories flush but never commit; the caller owns
  the transaction.
- **`UserRepository`:** `get_by_email` (case-insensitive), password hashing on create and
  update, and `authenticate` (inactive users are rejected).
- **`UnitRepository`:** `get_by_number`, `list_ordered`, and `list_with_topics` (eager-loaded,
  no N+1 queries).
- **`TopicRepository`:** `list_by_unit`, `get_by_title`, `list_by_difficulty`, and
  `get_with_content` (formulas and questions eager-loaded).

### Tests: 239 passing
| Suite | Tests | Covers |
|---|---|---|
| `tests/unit` | 189 | Security, schemas, model metadata, config/session, and syllabus integrity. SymPy checks each identity formula at 5 random rational points and must also catch a deliberately wrong identity. |
| `tests/integration` | 49 | Real PostgreSQL (`mathmentor_test`). The schema is built with the Alembic migration, and each test is rolled back. Covers model/migration drift, the downgrade/upgrade round trip, constraints and cascades at the database level, all repository methods, and the seed (counts, idempotency, update path). |
| `tests/api` | 1 | `/health` |

The integration fixtures refuse to run against any database whose name doesn't contain `test`.

### Quality gates
| # | Gate | Result |
|---|---|---|
| 1 | ruff format --check | PASS |
| 2 | ruff check | PASS (tests may use literal passwords and a seeded RNG: S105/S106/S311) |
| 3 | mypy app (strict) | PASS (36 files) |
| 4 | pytest -v | PASS (239/239) |
| 5 | coverage | PASS (100%; the threshold is now `fail_under = 90`) |
| 6 | flutter analyze | PASS |
| 7 | flutter test | PASS |

### Notes and follow-ups
- **Unit titles:** units 10 and 12 use the full textbook-style titles. Shorten them in
  `units.json` if the app needs short labels.
- **Topic lists:** the topic breakdown follows the standard HSC-I content. It should be checked
  against the DCAR textbook's exercise headings.
- **Seed deletions:** the seed never deletes rows that were removed from the JSON, because
  student progress may point to them.

**Phase 1 status: COMPLETE.** Committed as `b6fa48d`, together with the new `CLAUDE.md`.

---

## Phase 2: Authentication & Core API (2026-11-11)

### Authentication
- **Library:** PyJWT 2.15.1, signing with HS256. This is the one new dependency; it is free and
  open source.
- **Algorithm pinned:** the server only accepts HS256 and ignores the algorithm named in the
  token header. Unsigned `alg: none` tokens are rejected.
- **Token pair:** an access token (60 min) and a refresh token (7 days). Claims are `sub`,
  `type`, `iat` and `exp`.
- **`type` claim:** refresh tokens are rejected on protected routes, and access tokens are
  rejected by `/refresh`.
- **`SECRET_KEY`:** a random 64-character value, stored only in `backend/.env`. Settings refuse
  a key shorter than 32 characters.
- **Login timing:** `UserRepository.authenticate` checks a dummy hash when the email is
  unknown, so response time doesn't reveal which emails are registered.
- **Inactive users:** they can't log in or refresh, and their existing access tokens stop
  working.

### Endpoints (`app/api/`)
| Method | Path | Auth | Notes |
|---|---|---|---|
| POST | /api/v1/auth/register | public | 201 returns `UserRead`; 409 if the email is taken (including a simultaneous registration) |
| POST | /api/v1/auth/login | public | JSON `{email, password}` returns a `TokenPair`; 401 uses one generic message |
| POST | /api/v1/auth/refresh | public | `{refresh_token}` returns a new `TokenPair` |
| GET | /api/v1/auth/me | Bearer | the current user |
| GET | /api/v1/units/ | Bearer | 12 units in syllabus order |
| GET | /api/v1/units/{unit_id} | Bearer | 404 if missing |
| GET | /api/v1/units/{unit_id}/topics | Bearer | 404 if the unit is missing |
| GET | /api/v1/topics/{topic_id} | Bearer | |
| GET | /api/v1/topics/{topic_id}/formulas | Bearer | ordered by id |
| GET | /api/v1/topics/{topic_id}/questions | Bearer | ordered by id |
| GET | /health | public | |

- **ID validation:** path ids must be between 1 and 2³¹−1. Out-of-range ids get a 422 instead
  of reaching the database and causing a 500.
- **Error format:** every non-2xx response uses
  `{"error": {"code", "message", "details"}}`.
  - Codes: `not_found`, `validation_error`, `not_authenticated` (with a
    `WWW-Authenticate: Bearer` header), `conflict`, `method_not_allowed`, `internal_error`.
  - A 422 response lists `loc`, `msg` and `type` for each problem, but never echoes the rejected
    input, so passwords don't leak back.
  - A 500 response is generic; the actual exception goes to the server log.
- **CORS:** origins come from `CORS_ORIGINS` in `.env`. Credentials are off because tokens are
  sent in a header, not cookies. The native Android app doesn't send an `Origin` header, so CORS
  only matters for web clients.
- **Swagger:** served at `/docs`. The **Authorize** button takes the `access_token` from login.
- **App factory:** the app is built by `app.main.create_app()`, so each test gets a fresh,
  isolated app.

### Tests: 324 passing (+85)
| Suite | Tests | New coverage |
|---|---|---|
| unit | 204 | Token round trips, expiry, wrong type, wrong key, `alg: none`, malformed tokens, missing claims, secret-key length, CORS parsing |
| integration | 49 | Unchanged. Shared DB fixtures moved to `tests/conftest.py`. |
| api | 71 | Every endpoint: success cases, 401 (missing, garbage, expired, wrong-type, deleted-user and inactive-user tokens), 404, 422 (bad payloads, bad ids, no password echo), 409 (including a simulated race), 405, 500 (no leak, logged), CORS allow and deny, `/docs`, and an exact OpenAPI route list |

### Quality gates
| # | Gate | Result |
|---|---|---|
| 1 | ruff format --check | PASS |
| 2 | ruff check | PASS (two inline `noqa: S105` on non-secret strings: `"bearer"` and an error message) |
| 3 | mypy app (strict) | PASS (47 files) |
| 4 | pytest -v | PASS (324/324) |
| 5 | coverage | PASS (100%) |
| 6 | flutter analyze | PASS |
| 7 | flutter test | PASS |

### Decisions and follow-ups
- **Protected content:** all content routes require login, since the app is login-gated.
- **Login body:** login takes JSON rather than an OAuth2 form, because that's simpler for
  Flutter. Swagger uses HTTPBearer, so you paste the token in.
- **Stateless tokens:** there is no logout or revocation list yet, and no rate limiting on
  login. Both should be added before production.
- **No schema change:** the database is still at revision `f7794967963c`. Topic → formulas and
  questions now return in id order, which is ORM-only and needs no migration.

**Phase 2 status: COMPLETE.** Committed as `0e59ab3`, together with `docs/TESTING.md` and
`docs/PRD.md`.

---

## Phase 3: Gemini AI Integration + SymPy Verification (2026-11-11)

### What was built
| Module | Responsibility |
|---|---|
| `schemas/ai_schemas.py` | `TutorRequest` (question ≤ 500 characters, `topic_id`, `language` = `urdu_english` or `english`); `TutorResponse`; `VerificationStatus`; and `GeminiTutorAnswer`, the JSON contract for Gemini, which adds a `checks` field |
| `services/ai/prompts.py` | `SYSTEM_PROMPT` and `build_prompt`, built from `TutorPrompt`. That model has no personal fields, and `extra="forbid"` makes adding one an error. |
| `services/ai/privacy.py` | `scrub_pii` removes emails, Pakistani mobile numbers and CNICs from the question |
| `services/ai/gemini_service.py` | Builds the google-genai client lazily, requests JSON via `response_schema`, retries 5xx and network errors with backoff, maps every error to an `AIServiceError`, and falls back to plain text when the JSON is unusable |
| `services/ai/rate_limiter.py` | Sliding-window limits per minute and per day; logs a warning at 80% and returns 429 with `Retry-After` when full |
| `services/mathematics/verifier.py` | `verify_identity`, `verify_numeric` and `verify_expression`, each returning `VerificationResult` (`status`, `is_valid`, `confidence`, `error_message`, `points_checked`) |
| `services/tutor/tutor_service.py` | Loads the topic, unit and syllabus formulas from the DB, calls Gemini, runs SymPy in a worker thread with a timeout, combines the results and builds the response |
| `api/routes/tutor.py` | `POST /api/v1/tutor/ask` (requires a JWT). The user is authenticated but deliberately **not** passed to the service. |

### SymPy verification
- **Method:** each claim is evaluated numerically at 5 or more random rational points (one
  point if there are no variables). Sampling is seeded from the claim, so results are
  reproducible.
- **Status:**
  - `verified`: every claim held.
  - `failed`: at least one claim is wrong. The confidence is the share of points or claims
    that agreed.
  - `unverifiable`: nothing could be checked. This is not the same as wrong.
- **Hardening:** `parse_expr` uses `eval`, so Gemini's text is treated as hostile.
  - Only certain characters are allowed.
  - Attribute access, dunder names and Python keywords are rejected.
  - The namespace has no builtins at all.
  - Functions are built **unevaluated**. Otherwise `factorial(10**9)` would be computed while
    parsing, which is a denial-of-service risk found and fixed during this phase.
  - There are limits on length, node count, numeric exponents, power-tower depth and
    factorial size.
  - Evaluation is numeric only (`evalf`).
- **Accuracy bugs found by the tests and fixed:**
  1. Prose such as "the left side" was split into the symbols s·i·d·e, which produced a false
     "failed". Unknown multi-letter words are now reported as *unverifiable*.
  2. SymPy's `split_symbols` turned `a1` into `a*1`, so `a1 + a2 = 3a` would have *verified*.
     That transformation has been removed.

### Error handling
| Situation | HTTP | Code |
|---|---|---|
| Quota (Google 429 or the local limiter) | 429 + `Retry-After` | `ai_quota_exceeded` |
| Gemini 5xx or network failure (after retries) | 503 | `ai_unavailable` |
| Key rejected, model retired (404), or no key | 503 | `ai_not_configured` |
| Gemini took longer than its 25 s budget | 504 | `ai_timeout` |
| Empty reply | 502 | `ai_bad_response` |
| Non-JSON reply | **200** | plain-text answer, `unverifiable` plus a warning |
| SymPy timeout (5 s) | **200** | `unverifiable` plus a warning |

### Real Gemini check (one manual call, not a test)
`gemini-2.5-flash` returned **HTTP 404: "no longer available to new users"** for this API key.
The model list now offers `gemini-3.x` flash and flash-lite models. The pipeline handled the
failure correctly: a friendly 503 and no crash. A 404 now maps to `ai_not_configured` and
logs Google's message. **The model was not changed.** The user must choose a free-tier model
and set `GEMINI_MODEL`.

### Tests: 512 passing (+188)
| Suite | Tests | New in Phase 3 |
|---|---|---|
| unit | 354 | Verifier (correct and wrong identities, unverifiable input, 23 hostile or expensive inputs, unicode); Gemini service (prompt contents, PII scrubbing, JSON parsing and fallback, every error mapping, retries and backoff, timeout); rate limiter; result summarizing |
| integration | 62 | `TutorService` against the real DB and real SymPy with fake Gemini: verified, failed, unverifiable, partial, plain text, unknown topic, Gemini timeout, SymPy timeout |
| api | 96 | `/tutor/ask`: 200, 401, 422 (7 bad payloads), 404, 429, 502, 503 (×3), 504; a mocked `TutorService`; a **privacy test** checking that a registered user's name, email, phone, password and token never reach Gemini |

Gemini is faked in every test (`tests/fakes.py`).

### Quality gates
| # | Gate | Result |
|---|---|---|
| 1 | ruff format --check | PASS |
| 2 | ruff check | PASS |
| 3 | mypy app (strict) | PASS (56 files; SymPy is marked as untyped) |
| 4 | pytest -v | PASS (512/512) |
| 5 | coverage | PASS (100%) |
| 6 | flutter analyze | PASS |
| 7 | flutter test | PASS |

### Decisions
- **`checks` field:** added to Gemini's JSON contract. Prose steps can't be verified, so Gemini
  must also emit SymPy-checkable equalities.
- **`ask_tutor` return type:** it returns a `GeminiResult`, not a `TutorResponse`, because
  Gemini can't know `sympy_verified`. `TutorService` builds the `TutorResponse`.
- **Extra response field:** `verification_status` was added so the UI can tell "wrong" from
  "unverifiable".
- **No retry on failed checks:** a failed check doesn't trigger a second Gemini call, to
  protect free-tier quota.
- **Timeouts:** 30 s total, split into 25 s for Gemini and 5 s for SymPy.
  `GEMINI_TIMEOUT_SECONDS` changed from 30 to 25.

**Phase 3 status: COMPLETE.** Committed as `f5401c9`.

---

## Fix: Gemini model update (2026-11-11)

- **Models:** `GEMINI_MODEL=gemini-3.5-flash` (primary) and
  `GEMINI_FALLBACK_MODEL=gemini-3.1-flash-lite`, both chosen by the user. The defaults in
  `config.py` match.
- **Fallback:**
  - **Trigger:** the fallback is tried **only when the primary returns HTTP 404**. A 404 is
    never retried. Quota, auth and 5xx errors keep their existing handling and do not switch
    models.
  - **Memory:** a model that returned 404 is skipped for the rest of the process. If every
    model is marked unavailable, they are all probed again.
  - **Both fail:** if both models return 404, the response is 503 `ai_model_unavailable`
    ("The AI tutor's language model is not available right now. Please try again later."),
    and the server logs which models were tried.
- **Logging:** `GeminiResult.model` records which model answered. It appears in the log
  summary.
- **Tests:** 9 new ones (fallback success, the skip-after-404 cache, both models failing,
  re-probing, no or duplicate fallback, non-404 errors not falling back). **521 passing, 100%
  coverage, all 7 gates pass.**
- **Live check (one real request, real HTTP server):** `POST /api/v1/tutor/ask` with "What is
  a complex number? Explain with example." returned **HTTP 200 in 9.5 s**, answered by
  `gemini-3.5-flash` (no 404 or fallback in the server log). The answer had 5 Roman-Urdu/English
  steps and 2 formulas, with `verification_status: verified` and confidence 1.0. The temporary
  test user was deleted afterwards.
- **Follow-up:** `LOG_LEVEL` is not wired to Python logging yet, so the app's INFO logs (for
  example the answering model) are not printed. Fixed below.

---

## Fix: logging setup and quota fallback (2026-11-11)

**Logging**
- **Configuration:** `app/core/logging.py` attaches one handler to the `app` logger at
  `LOG_LEVEL`, from `create_app`. Calling it again is safe, and records still propagate, so
  pytest's `caplog` keeps working.
- **Validation:** `LOG_LEVEL` is case-insensitive and must be one of DEBUG, INFO, WARNING,
  ERROR or CRITICAL.
- **Request lines:** `app/api/middleware.py` logs `METHOD /path -> status (ms)` for every
  request, including ones that crash with a 500. It never logs query strings, headers or
  bodies.
- **Tutor log:** "Tutor answer received" now appears, showing
  `{"model", "structured", "steps", "checks"}`.
- **Checked on a real server:** `INFO app.request: GET /health -> 200 (53 ms)`.

**Quota fallback (429)**
- **Trigger:** when the primary returns 429, the service tries `gemini-3.1-flash-lite`. A 429
  is never retried on the same model.
- **Cooldown:** a model that returned 429 is skipped until its cooldown ends. The cooldown
  uses Google's `RetryInfo.retryDelay` (for example `37.2s` becomes 38 s), or 60 s if there is
  none.
- **Everything cooling down:** if every model is cooling down, the tutor returns 429 right
  away with an accurate `Retry-After`, without spending a request.
- **Mixed failures:** primary 404 plus fallback 429 returns 429 (quota). Both 429 return 429
  with the shorter wait.
- **Unchanged:** 5xx, 400 and 401/403 errors never switch models. The local `RateLimiter` is
  app-wide (both models share the 10/min and 250/day budget) and does not trigger the
  fallback.

**Results:** 23 new tests, **544 passing** (unit 386, integration 62, api 96), **100%
coverage, and all 7 gates pass.**

---

## Phase 4: Flutter Android app (2026-11-11)

### Screens
| Screen | What it does |
|---|---|
| Splash | Logo and spinner. Checks the stored JWT with `/auth/me`: a valid token goes to Home, no token or an expired one goes to Login, and offline goes to Home, which offers retry. |
| Login | Email and password with validation. The button disables and shows a spinner while busy. Errors are bilingual. Shows "Session khatam ho gaya" after a forced logout. Links to Register. |
| Register | Name, email and password (validated with the backend's rules). Logs in automatically and goes to Home. Handles "email already registered". |
| Home | "MathMentor AI" app bar with a logout button (confirms first), a greeting, 12 unit cards (number, title, page) and pull to refresh. |
| Unit detail | Unit header and topic cards with a difficulty badge (easy green, medium orange, hard red). Pull to refresh. |
| Topic detail | Header, a prominent **Ask AI Tutor** button, expandable formula cards (SymPy syntax shown in textbook form, e.g. `I**2` becomes `i^2`), and recent questions. |
| Tutor | A topic context bar, a chat list, and the "Apna sawal likhein..." input (500-character limit). Shows a loading animation while Gemini answers, then a response card (see below). Errors are friendly, with a retry button. A language menu switches between Urdu + English and English. |

The tutor's response card shows:
- A **verification badge**: SymPy verified ✓, Possible mistake found, or Not verified.
- A **yellow warning box** when the backend sends a warning.
- The **explanation**, rendered as Markdown.
- **Numbered steps**, with Gemini's own "Step N:" prefix removed.
- **Formula chips** for the formulas used.

### Architecture
- **Services:**
  - `ApiService` sends a Bearer JWT with every request. On a 401 it tries one silent refresh
    (shared by requests that fail at the same time), then retries the request. If the refresh
    fails, it clears the tokens and sends the student to Login.
  - Every failure becomes an `ApiException` with an Urdu/English message.
  - Responses are always decoded as UTF-8, which Urdu text and math symbols need.
  - `AuthService` handles login, register and logout. `StorageService` holds the tokens and
    each topic's recent questions, and wipes both on logout.
- **Providers:** `AuthProvider` (session state) and `UnitsProvider` (units, topics and formulas
  cached in memory; stale data is kept when a refresh fails).
- **Navigation:** the app root listens to `AuthProvider`. Logout or an unrecoverable 401
  clears the cache and resets to Login.
- **Error messages:**
  - No internet: "Internet connection check karein."
  - Server down (connection refused, 502/503 without an AI code): "Server se connection nahi
    hua..."
  - AI unavailable (503/502 with an `ai_*` code): "AI tutor abhi available nahi, thodi der baad
    try karein."
  - Timeout (client side, or 504): "Request timeout, dobara try karein."
  - Quota (429): "AI tutor abhi bohat busy hai..."
- **API URL:** `http://10.0.2.2:8000` by default. Override it at run time with
  `--dart-define=API_BASE_URL=...`, with no code change.

### Decisions and deviations from the spec
| Spec | Done | Why |
|---|---|---|
| `flutter_markdown ^0.6.0` | `flutter_markdown_plus ^1.0.12` | `flutter_markdown` is discontinued; pub.dev names this as its replacement (same API) |
| `google_fonts ^6.0.0` | Poppins bundled through `fonts:` in `pubspec.yaml` (OFL licence) | `google_fonts` pulls in `objective_c`, whose native build hook fails because the Flutter SDK path contains a space. Bundling also works offline and gives true weights. |
| Package versions | `http ^1.6.0`, `provider ^6.1.5`, `shared_preferences ^2.5.6`, `loading_animation_widget ^1.3.0` | Current releases |
| Min Android API 21 | API 24 (Flutter's default) | Flutter 3.47 refuses to build below API 23 |
| Splash: "token valid" | Checked with `/auth/me` | A stored token alone doesn't prove the session is still valid |
| On 401, go to login | Silent refresh first | The access token lasts 60 minutes; without a refresh, students would be logged out every hour |
| Recent questions | Stored on the phone, per topic, newest first, max 5 | There is no backend history yet. They are cleared on logout. |
| Plain HTTP | Allowed in debug and profile builds only | Android blocks cleartext HTTP by default; release builds need HTTPS |

Two real bugs were caught by the widget tests and fixed: the splash spinner overflowed its
box, and a test helper's variable shadowed a constant.

### Tests
- **Flutter:** 87 passing, with **97.5% line coverage**. Everything runs against a mocked HTTP
  client (`FakeBackend` in `test/helpers.dart`); no real API calls.
  - `ApiService` (24): auth headers, refresh, error mapping, network, timeout, UTF-8.
  - Storage, models and validators (18).
  - Splash, login and register, session handling (19).
  - Home, unit and topic screens (11).
  - Tutor screen (15).
- **Backend:** unchanged, 544 passing with 100% coverage.

### Quality gates
| # | Gate | Result |
|---|---|---|
| 1 | ruff format --check | PASS |
| 2 | ruff check | PASS |
| 3 | mypy app | PASS |
| 4 | pytest -v | PASS (544) |
| 5 | coverage | PASS (100%) |
| 6 | flutter analyze | PASS (strict casts, extra lints) |
| 7 | flutter test | PASS (87) |

### Not verified yet
The Android SDK is not installed, so the app has **not run on an emulator or phone**. It has
only been analyzed and widget-tested. See `README.md` for how to run it.

**Phase 4 status: COMPLETE. Waiting for approval before starting Phase 5.**

---

## Phase 5: Practice & progress tracking (2026-11-11)

### Backend
- **Answer key** (migration `379d357d50ab`): `practice_questions` gains `correct_answer`,
  `answer_explanation` and `options` (JSON, the 4 MCQ choices). A check constraint ties
  `question_type = 'mcq'` to `options IS NOT NULL`. Existing rows are backfilled with an empty
  answer key (not gradable) until the seed runs again.
- **Seed:** all 36 questions now have an answer and an explanation. 16 became MCQs: graph
  regions, matrices, triangle solutions, general solutions and domain/range can't be graded
  fairly as free text. The other 16 are short or long, plus the 4 proofs. The seed
  validates every MCQ: 4 distinct options, and the answer must be one of them. The correct
  option's position varies (A to D).
- **New table `practice_attempts`:** one row per submission. It drives streaks and "points only
  once per question".
- **`student_progress`** gains `correct_count` and `points`; `score` is now the topic accuracy (%).
- **Endpoints** (all JWT):
  - `GET /practice/random?unit_id=&count=5` returns questions without answers; proofs are excluded.
  - `POST /practice/submit` returns `is_correct`, `correct_answer`, `explanation`,
    `points_earned`, `new_total_points`, `streak`, `encouragement` and `already_solved`.
  - `GET /progress/` returns points, attempts, correct answers, accuracy, streak and per-unit
    progress.
  - `GET /progress/weak-topics` returns topics with accuracy below 60%, weakest first.
- **Grading** (`services/practice/answer_matching.py`), with no Gemini call:
  - MCQ: exact, case-insensitive match on the option text or its letter A to D.
  - Short and long answers are checked by SymPy first. Answers are split into parts and each
    part is compared mathematically:
    - Labels are matched by name (`R = 65/8, r = 4`).
    - Unordered roots: `2 ± 3i` equals `2 + 3i, 2 - 3i`.
    - `i` is read as the imaginary unit.
    - Degrees are converted: `-30°` and a bare `-30` both match `-π/6`.
    - `√`, units (`28.87 m`), `≈` and thousands separators are handled.
    - Decimals are accepted when correctly rounded to at least 2 places: `9.95` matches
      `9.950`, `9.94` does not.
  - Anything that isn't maths falls back to `difflib` similarity (at least 0.85).
  - Grading runs in a worker thread with the 5 s SymPy timeout and falls back to similarity
    if that runs out.
  - Student text goes through the hardened parser (`verifier.parse_math`).
- **Points:**
  - Base points by difficulty: easy 10, medium 20, hard 30.
  - Bonus: +5 for a correct answer in under 60 s.
  - A wrong answer earns 0.
- **Encouragement:**
  - "Shabash! N sawaal lagataar sahi! 🔥" (streak ≥ 3)
  - "Bilkul sahi! Bohat acha! ✅"
  - "Himmat mat haro! Agle mein zaroor sahi hoga 🌟" (lost a streak of ≥ 3)
  - "Koi baat nahi, dobara koshish karo 💪"
- **Concurrency:** submit locks the user row (`SELECT ... FOR UPDATE`), so one student's
  submissions can't interleave.

### Flutter
- **Bottom navigation:** Units, Practice and Progress. Tabs are built the first time they are
  opened. Practice keeps its session while switching tabs; Progress reloads every time it is
  opened.
- **Practice screen:**
  - Shows 5 random questions one at a time, each with "Sawaal 1/5", a difficulty badge, the
    unit and topic, and the question.
  - Answers: MCQs have 4 lettered option buttons; other questions use a text field.
  - Submit shows a spinner while the answer is graded.
  - The result card shows ✅ or ❌, the correct answer, the explanation, points, the
    encouragement and the streak. After grading, the options are locked and the correct one
    is marked.
  - The screen auto-scrolls to the result.
  - "Agla Sawaal" moves on. After the last question, a summary shows points and right/wrong
    counts, with "Dobara Khelo" and "Home".
- **Progress screen:**
  - Stats card: 🏆 points, accuracy, 🔥 streak, attempted.
  - Unit progress bars: red below 40%, orange 40–70%, green above 70%.
  - Weak topics are shown in red with a "Practice karein" button, which opens practice for
    that unit.
  - Pull to refresh.
- **New code:**
  - Models: `practice_question`, `practice_result`, `progress`.
  - Services: `practice_service`, `progress_service`.
  - Widgets: `practice_result_card`, `progress_widgets`.
  - Route: `/practice` with `PracticeRouteArgs`.

### Decisions
| Spec | Done | Why |
|---|---|---|
| MCQ needs options | Added an `options` JSON column. 16 questions became MCQs (question text unchanged). | None of the 36 questions were MCQs before, and several could not be graded as free text |
| Answers for proofs | Stored, but proofs are excluded from `/practice/random`; submitting one returns 422 `question_not_gradable` | A proof can't be checked by SymPy or string matching without AI |
| Points on every correct answer | Points only the **first** time a question is solved (`already_solved` flag); repeats still count for accuracy and streak | The answer is revealed after each submission, so repeats would let students farm points |
| `progress_percent` | Sum of topic accuracies ÷ topics in the unit that have gradable questions (`topics_total`) | Gives 100% when every practisable topic is fully correct. `avg_score` averages only the attempted topics. |
| "Streak broken" message | Shown when a streak of ≥ 3 (the 🔥 threshold) is lost | One correct answer isn't a streak |
| Answer tolerance | Correctly rounded decimals with at least 2 places | `0.97` for `(√6+√2)/4` is right; `1` is not |

A test caught that no MCQ had its answer at option A, so 4 were reordered. Another
caught that SQLAlchemy stores Python `None` as JSON `null`, not SQL NULL, which broke the
check constraint (fixed with `JSON(none_as_null=True)`). Writing the navigation tests also
showed that the result card could sit below the fold, so the practice screen now
auto-scrolls to it.

### Environment
The Flutter SDK now lives at `C:\src\flutter`, with no space in the path. The old
`.dart_tool/package_config.json` still pointed at the previous location and made
`flutter analyze` report 2134 errors; `flutter pub get` fixed it. The Android SDK is still
missing.

### Tests
- **Backend:** 842 passing (+298), 100% coverage (unit 627, integration 88, API 127). New:
  - `test_answer_matching` (144): MCQ, SymPy equivalence, rounding, labels, degrees, hostile
    input, similarity.
  - `test_practice_rules` (22): `evaluate_answer`, `calculate_points`, `get_encouragement`,
    the grading timeout.
  - Syllabus answer key:
    - Every short or long answer key is graded by SymPy, not by text similarity.
    - A typical student answer is accepted for each of the 16 short/long questions.
    - The MCQ checks above (4 options, answer present, varied position).
  - `test_progress_repository` (10): every method, plus isolation between students.
  - `test_practice_service` (12): first solve, repeat solve, streak, broken streak, letter
    answers, ungradable questions, 404, the timeout fallback, random selection.
  - `test_practice` API (31): submit correct, wrong and invalid; random; progress; weak topics;
    no answer leaks; auth.
  - Migrations: the answer fields exist; upgrading from Phase 4 backfills existing rows.
- **Flutter:** 122 passing (+35), **98.3% line coverage**, all against mocked HTTP:
  - Practice screen (12).
  - Progress screen (9).
  - Bottom navigation (4).
  - Practice and progress services and models (10).

### Quality gates
| # | Gate | Result |
|---|---|---|
| 1 | ruff format --check | PASS |
| 2 | ruff check | PASS |
| 3 | mypy app | PASS |
| 4 | pytest -v | PASS (842) |
| 5 | coverage | PASS (100%) |
| 6 | flutter analyze | PASS |
| 7 | flutter test | PASS (122) |

### Live check
I seeded the dev DB, then called random, submit (wrong answer), progress and weak-topics with
`TestClient` against the real database. All returned 200 with the expected data, and the
temporary user was deleted afterwards.

**Phase 5 status: COMPLETE. Waiting for approval before starting Phase 6.**

## Phase 6: Final polish, phone testing prep & APK build (2026-11-11)

This is the final phase: **MathMentor AI v1.0 is complete.** There were no backend code
changes and no new migration (still `379d357d50ab`).

### 6.1 Configuration checks
- **API URL:** chosen at build time.
  - The default is the emulator, `http://10.0.2.2:8000`.
  - `--dart-define=API_TARGET=usb` uses `http://127.0.0.1:8000`, for use with
    `adb reverse tcp:8000 tcp:8000`.
  - `--dart-define=API_BASE_URL=...` overrides both.
  - The rule lives in `ApiConfig.baseUrl` and is tested through `ApiConfig.resolveBaseUrl`.
- **Manifest:**
  - The `INTERNET` permission is in the main manifest, so it applies to all builds.
  - A new `network_security_config.xml` per build type controls plain HTTP. The main
    (release) config is HTTPS-only except `127.0.0.1` and `localhost`, which is loopback
    and so safe. The debug and profile overlays allow plain HTTP everywhere.
- **minSdk** is now an explicit `24`, instead of `flutter.minSdkVersion`.

### 6.2 UI polish
- **App icon:** `+ − × ÷` in amber and white on the app blue (#1565C0).
  - Drawn with Pillow by `mobile/tool/make_icon.py`, then generated with
    `flutter_launcher_icons` 0.14.4 into the legacy mipmaps plus an adaptive icon (v26+).
- **Loading states:** every screen that calls the API already had a loader (splash,
  auth buttons, units, topics, formulas, tutor, practice, progress). The Progress screen
  now also shows a thin refresh bar over cached data.
- **Empty states:**
  - No progress: "Abhi koi sawaal hall nahi kiya, practice shuru karein! 📚", with a
    *Practice shuru karein* button.
  - No weak topics: "Bohat acha! Koi kamzor topic nahi hai! 🌟".
- **Keyboard:**
  - A `DismissKeyboard` wrapper in `MaterialApp.builder` closes the keyboard when the
    student taps outside a field. Buttons and fields still win their own taps.
  - The tutor listens to `didChangeMetrics` and scrolls to the latest answer when the
    keyboard opens.
- **Back button:**
  - Logout confirmation already existed.
  - The tutor asks before discarding a typed but unsent question. A question pre-filled
    from *Recent questions* is already saved, so it doesn't ask in that case.
  - Back on the Practice or Progress tab returns to Units instead of closing the app.

### 6.3 Error resilience
- Normal requests now time out after **30 s** (was 15 s) and show "Request timeout,
  dobara try karein" with a retry button. The tutor keeps its 40 s budget (the backend
  caps at 30 s), so a ~10 s Gemini answer is comfortable.
- Silent token refresh followed by a retry of the original request already existed in
  `ApiService` (Phase 4). It is now also covered by a full-app widget test: the topics
  call gets a 401, the app refreshes, the call is retried, and the topics appear without
  sending the student to Login.

### 6.4 Performance
- Units, topics and formulas were already cached in memory by `UnitsProvider`. A new
  test checks that each is fetched only once.
- `ProgressService` now keeps the last summary and weak topics. `ProgressScreen` shows
  them instantly and refreshes in the background. The cache is wiped on logout, so the
  next student never sees it.

### 6.5 Android SDK
`flutter doctor` still reports **Unable to locate Android SDK**. Android Studio is not
installed, so the app has still never run on a device and no APK could be built in this
session. The exact setup steps are in `README.md` §3. The Visual Studio warning only
matters for Windows desktop builds.

### 6.7 Release build preparation
- `android/app/build.gradle.kts` reads `android/key.properties` when it exists, and signs
  release builds with it. Otherwise it falls back to the debug key, so that
  `flutter run --release` works.
- `android/key.properties.example` is the template. `key.properties`, `*.jks` and
  `*.keystore` were already gitignored.
- `docs/RELEASE.md` covers keytool, `key.properties`, URL choice, `flutter build apk
  --release`, split-per-ABI, App Bundle, `apksigner verify`, versioning and a checklist.
- **Not verified:** the Gradle signing block and the network security config have not
  been compiled, because there is no Android SDK. Run `flutter build apk --release` once
  the SDK is installed.

### Tests
- **Backend:** 842 passing, 100% coverage (unchanged).
- **Flutter:** 137 passing (+15), **98.3% line coverage**.
  - The new `test/screens/polish_test.dart` covers:
    - URL resolution and timeouts.
    - Tap-outside closes the keyboard.
    - The keyboard scrolls the chat.
    - The tutor back-button guard (4 cases).
    - Home back goes to Units.
    - Cached progress with a background refresh.
    - Logout wipes the progress cache.
    - Units and topics are fetched once.
    - Silent refresh, then retry, mid-session.
  - Progress tests were updated for the new empty states.

### Quality gates
| # | Gate | Result |
|---|---|---|
| 1 | ruff format --check | PASS |
| 2 | ruff check | PASS |
| 3 | mypy app | PASS |
| 4 | pytest -v | PASS (842) |
| 5 | coverage | PASS (100%) |
| 6 | flutter analyze | PASS |
| 7 | flutter test | PASS (137) |

### Known limitations (v1.0)
- Never run on a real device yet, because the Android SDK is missing. Follow
  `README.md` §3–5.
- Tokens are stateless, with no revocation, and there is no login rate limiting. Add both
  before any public deployment, and serve the backend over HTTPS.
- The topic list is a best-guess reconstruction and must be checked against the DCAR
  textbook.
- The caches are in memory only, so there is no offline mode across app restarts.

**PROJECT COMPLETE: MathMentor AI v1.0.**

## UI upgrade: Glassmorphism + dark/light mode (2026-11-12)

This was a mobile-only redesign. The backend was not touched, and every existing
feature still works.

### Design system
- `GlassPalette` is a `ThemeExtension` holding the two palettes from the spec:
  - **Dark (the default):** `#0A0E21` → `#1A1F3A`, glass white 8%, border white 15%,
    accent `#4FC3F7`, amber `#FFB74D`, success `#69F0AE`, error `#FF5252`.
  - **Light:** `#F0F4FF` → `#E8F0FE`, glass white 60%, border white 80%, accent
    `#1565C0`, amber `#F57C00`, success `#2E7D32`, error `#C62828`.
  - Because it lerps, the 400 ms theme switch animates every glass colour.
- The old fixed `AppColors` class was removed so no screen can keep a colour that is
  wrong in one of the two modes.
- Typography uses Poppins throughout: heading Bold 24 / -0.5, subheading SemiBold 18,
  body 14 / 1.5, caption 12 at 70%. Headings use `GradientText`, a `ShaderMask`.
- Screens fade into each other (300 ms). Cards fade and slide in (200 ms). Buttons
  shrink to 95% while pressed (100 ms). MCQ colours change over 250 ms.

### Widgets
- `GlassCard` replaces every `Card`. It has a gradient hairline border, an outer-only
  shadow, an optional tint or glow, and an optional blur.
- `GradientBackground` paints the gradient plus three orbs, and provides the
  `BackdropGroup`.
- `GlassScaffold` gives every screen a transparent app bar with the theme toggle.
- `GlassBottomBar` is the frosted bottom navigation and tutor input bar.
- `ShimmerBar` is the loader.
- Also added: `GradientButton`, `GlassPill`, `GradientCircle`, `SectionHeader`,
  `Appear` and `TapScale`.

### Performance on low-end phones
- The blur uses `BackdropFilter.grouped`, so all glass surfaces on a screen share one
  backdrop read.
- The 12 unit cards and other list cards skip the blur; their fill alone reads as
  glass over the already-soft background.
- The orbs are radial gradients, not real blurs. They drift in once over 1.2 s, and
  then the screen is static, with no repainting while idle.
- When Android's "Remove animations" setting is on, there is no blur and no motion.
  This is the low-end fallback.

### Problems found along the way
- **ListTile ripples hidden:** a test caught that a `ListTile` inside a glass card
  would draw its ripples under the fill. `GlassCard` now provides a transparent
  `Material`.
- **flutter_animate timers:** flutter_animate schedules a `Future.delayed` for every
  widget. Card entrance animations therefore use a small `AnimationController`
  instead (`Appear`). flutter_animate is kept for the splash title.
- **Grey light-mode cards:** in light mode a normal shadow showed through the
  translucent glass and turned the cards grey. Fixed with `BlurStyle.outer`.

### Tests
- **Flutter:** 168 passing (+31, in `test/screens/theme_test.dart`), 98.8% line coverage.
  The new tests cover:
  - `ThemeProvider` toggling and saving, and the saved setting surviving logout.
  - The toggle on every screen, and the 400 ms colour transition.
  - The fade page transition.
  - The splash animation, and that it stops with reduced motion.
  - Blur present, and blur skipped by the fallback.
  - The appear, press-scale and shimmer animations.
  - The palette values from the spec, and the type scale.
- **Updated existing tests:** palette colours instead of `AppColors`; the new stat
  tiles; `+N pts`; and the gradient progress bar.
- **Backend:** 842 passing, 100% coverage (unchanged).

### Quality gates
All 7 PASS: ruff format, ruff check, mypy, pytest (842), coverage (100%),
flutter analyze, and flutter test (168).

## Feature: Smart Question Solver (2026-11-12)

A student who doesn't understand a question types:
- the chapter name,
- the question,
- the book's answer (optional).

The AI then solves it step by step in the Pakistani textbook pattern and explains
everything in Urdu/English.

### Backend
- **Endpoint:** `POST /api/v1/solver/solve`. It needs JWT and has a 45 s cap.
- **Request:** chapter (max 200 characters), question (max 1000), book answer
  (optional, max 500; an empty string counts as none), grade level, and language.
- **Response:** the full solution text plus structured `steps[]` and everything else
  the spec lists.
- **How Gemini's answer becomes the solution:**
  - Gemini returns structured JSON (`GeminiSolverAnswer`).
  - The server renders the §7.6 text pattern itself in `render_solution`: Sawal,
    Diya hua, Poochha gaya, Hal, Qadam n, Jawab, Exam Tip.
  - So the pattern is always exact, even if the model's own formatting drifts.
- **The prompt:**
  - It contains every instruction from the spec, including "expert Pakistani math
    teacher", "koi step skip mat karo", textbook notation and the mandatory exam tip.
  - With a book answer it adds "Book ka jawab hai: X. Isi jawab tak pohoncho."
  - The prompt model has no personal fields, and every free-text field is scrubbed of
    contact details.
- **Verification:**
  - `sympy_verified` comes from the claims Gemini lists, such as the answer
    substituted back into the equation. It uses the same rules as the tutor.
  - `answer_verified` means "a book answer was given, and our answer is equivalent
    to it". It reuses the practice grader, so these count as matches:
    - `2, 3` vs `x = 3, x = 2`,
    - `5 + 2i` vs `2i + 5`,
    - `1/√2` vs `sqrt(2)/2`,
    - `0.5` vs `1/2`.
    Non-mathematical answers fall back to close text similarity.
- **Warnings (Urdu/English):**
  - The answer doesn't match the book (book misprints happen; confirm with the
    teacher).
  - SymPy suspects a mistake.
  - The checks took too long.
  - The answer came back unstructured. The raw text is still shown, nothing is lost.
- **`GeminiService` change:** `_call` / `_call_model` now take the system prompt,
  response schema and per-attempt time. The solver gets 40 s; the tutor keeps exactly
  its old 25 s and prompt.

### Flutter
- **Navigation:** Solver is the second bottom-nav tab (Units, Solver, Practice,
  Progress). It is fixed type, so all four labels show.
- **Screen:** a glass form, then a glass shimmer while solving (20–40 s), then the
  result:
  - A header with the chapter badge, difficulty, "Tareeqa: method" and the question.
  - Expandable Qadam cards: "Pehla Qadam", "Doosra Qadam" and so on, with the step
    title as subtitle. The first is open. Formula and Calculation appear in
    monospace boxes.
  - Formula chips and concept chips.
  - An answer card:
    - "Jawab: …".
    - When a book answer was given: a green "✅ Book ke jawab se match karta hai!",
      or a red "❌ Book ke jawab se match nahi" with the book's answer and a note.
    - The SymPy pill.
  - The amber 💡 Exam Tip.
  - "Dobara Solve Karo", which keeps the chapter and clears the rest.
  - "AI Tutor se poochein", which works like this:
    - It matches the chapter name to a syllabus unit. It compares words, and a
      5-letter prefix is enough, so "trigonometry" finds "Trigonometric".
    - If nothing matches, the student picks the unit from a list.
    - It then opens the tutor with the question pre-filled, cut to the tutor's
      500-character limit.
- **A fix found by the screenshot check:** the button showed both a 🔍 emoji and the
  search icon. Only the icon is kept now.

### Tests
- **Backend:** 901 passing (+59), 100% coverage.
  - `tests/unit/test_solver.py` (42 tests):
    - schema limits,
    - prompt content with and without a book answer,
    - the textbook pattern and its order,
    - JSON parsing,
    - answer equivalence (6 matching and 3 non-matching cases),
    - the service: no book answer, matching, mismatch, wrong maths, unstructured
      replies, the Gemini timeout, the check timeout, quota errors, the solver
      config, PII scrubbing.
  - `tests/api/test_solver.py` (17 tests): success, answer match and mismatch, empty
    book answer, 401, 422 (8 cases, input never echoed), 504, 429 with
    `Retry-After`, 503, and privacy.
- **Flutter:** 188 passing (+20), 99.0% line coverage.
  - `test/screens/solver_screen_test.dart` covers:
    - form validation and limits,
    - the loading state,
    - the result with and without a book answer, matching and not matching,
    - step expansion,
    - the unstructured fallback,
    - timeout and retry,
    - Dobara Solve,
    - Ask Tutor: unit matched, picker, picker cancelled, no topics, long question,
    - the tab position,
    - the helpers.

### Quality gates
All 7 PASS: ruff format, ruff check, mypy, pytest (901), coverage (100%),
flutter analyze, and flutter test (188).

### Not verified
- No live Gemini call has been made yet; Gemini is faked in every test, as always.
- The first real solve should be checked on the phone, with a book answer and without.

## 2026-11-13 — Chapter dropdown, Board Exam Answer, Gemini fixes, Vercel hosting

### Done
- Solver chapter dropdown (12 units); Board Exam Answer card (exam_solution -> exam_answer).
- Bug: genai.Client was garbage-collected, closing its HTTP client; retries then failed
  with "client has been closed" (500). Fixed by keeping the client referenced.
- Bug: network errors from the SDK are httpx2 errors, but the code caught httpx ones
  (and httpx was only a dev dependency, so the server could not even start on Vercel).
- Fallback model also on 503 after retries and on timeout (gemini-3.5-flash was
  overloaded/hanging during testing; fallback answered correctly).
- Login rate limiting in the database (migration 8fb3315cb533).
- Hosted: Vercel (backend) + Neon (Postgres), both free. Live E2E over the internet:
  register, login, units, topics, practice, progress, solver (book answer matched, exam
  answer present), tutor, rate limit — all pass. Release APK built for the hosted URL.
- Gates: backend 934 tests, 100%; Flutter 193 tests, 99.0%.

### Not verified
- The release APK has not yet been opened on a phone using mobile data (the phone was
  disconnected from the PC before that test).
- Home Wi-Fi blocks phone <-> PC traffic (router AP isolation), so the local Wi-Fi APK
  mode does not work on this network.


## 2026-12-07 — Three app languages: English, Urdu (RTL), Roman Urdu

### Decisions (user, 2026-12-07)
- The language covers the whole app UI AND the AI answers.
- English means English only. Urdu means Urdu script, right-to-left; maths stays in
  standard notation. Roman Urdu is the existing "urdu_english" mix, which stays the default.
- The Board Exam Answer stays English, because it is an answer-sheet write-up.
- Syllabus content (unit, topic and formula titles, practice answer explanations) stays
  English.

### Backend
- `Language` enum: + `urdu`. The tutor and solver prompts get an Urdu-script instruction
  that keeps maths, final answers, exam_solution and checks in English notation.
- New `app/services/messages.py`: every student-facing server text in 3 languages
  (`LocalizedText`, `localize`):
  - tutor warnings,
  - solver warnings and tip,
  - solution headings (Sawal / سوال / Question ...),
  - practice encouragement.
- Tutor `VerificationSummary.warning` is now a LocalizedText, resolved with the request
  language.
- `render_solution(answer, language)` uses the localized headings.
- POST /practice/submit accepts `language` (default urdu_english).
- Behaviour change: with the default language, tutor warnings are now Roman Urdu (they
  were English). Solver warnings no longer append the English sentence in brackets.
- Ruff: RUF001 is ignored for messages.py and the tests, because Urdu letters look like
  Latin confusables.

### Flutter
- New `lib/l10n/app_language.dart` (AppLanguage: apiValue, nativeName, locale, isRtl).
- New `lib/l10n/app_text.dart` (AppText: every UI text as `_t(en, ur, roman)`;
  `AppText.of(context)` through AppTextScope, which falls back to Roman Urdu).
- New LanguageProvider, saved in SharedPreferences under `appLanguage`; it survives logout.
- MaterialApp gets `locale`, `supportedLocales` (en, ur) and
  GlobalMaterialLocalizations, which makes Urdu RTL. New SDK dependency:
  `flutter_localizations`.
- LanguageMenuButton (key `language-menu`, items `language-<apiValue>`) sits in every app
  bar, next to the theme toggle. It replaces the tutor-only menu (TutorLanguage was
  removed).
- Tutor, solver and practice send the app language.
- AuthProvider stores the ApiException (`error`), not the text, so the message changes
  language with the app.
- Validators take an optional AppText.
- `Difficulty` no longer has a label.
- PracticeRouteArgs/PracticeScreen take `unitNumber` instead of `title`.
- Maths stays left-to-right inside Urdu: the exam answer lines, step formula/calculation
  boxes and the final answer use `TextDirection.ltr`.
- Urdu glyphs come from the phone's system font; Poppins has no Arabic letters.

### Quality gates
All 7 PASS:
- ruff format and ruff check,
- mypy,
- pytest (971), coverage (100%),
- flutter analyze,
- flutter test (211, 99.0% line coverage).

### Not verified / to do
- **The hosted backend (Vercel) must be redeployed before a new APK is used.** The old
  server rejects `language: "urdu"`, and also any `language` field in /practice/submit,
  which returns 422 (strict input).
- The Urdu layout has not been seen on a real phone yet. The test renderer shows Urdu as
  boxes.
- No live Gemini call has been made in Urdu yet.

## 2026-12-07 — Settings tab

### Done (user-approved)
- New 5th bottom-nav tab **Settings** (`lib/screens/settings/settings_screen.dart`),
  `HomeScreen.settingsTab = 4`. It contains:
  - an account card (initial, name, email; the email stays LTR in Urdu),
  - Theme: a dark-mode switch (`settings-dark-mode`),
  - Language: three options with a tick (`settings-language-<apiValue>`),
  - Data: "Clear recent questions", with a confirmation
    (`StorageService.clearRecentQuestions`); it keeps tokens and preferences,
  - About: name, version (`AppStrings.version`, kept in step with pubspec) and an AI/SymPy
    note,
  - Logout (`logout-button`, confirmation `logout-confirm`). It moved here from the Units
    app bar.
- The theme toggle and language menu now show only on screens before login
  (`GlassScaffold(showPreferenceButtons: true)` on Login/Register). Inside the app they
  live in Settings.
- Every Settings text is in AppText (all 3 languages).
- Tests: new `test/screens/settings_test.dart`; theme, logout, navigation and tutor tests
  updated. New helpers: `openSettingsTab` and `tapLogout`.

### Quality gates
- Backend: unchanged since the language feature (971 tests, 100% coverage).
- Flutter: analyze is clean; 217 tests; 99.0% line coverage.

## 2026-12-07 — Email verification, stricter validation, forgot password (batch parts 1-2)

### Decisions (user, 2026-12-07)
- A 6-digit email code on register. Login works only with a verified email.
- Codes are sent through the user's own Gmail with an App Password (SMTP).
- Forgot password works with a 6-digit code by email, then a new password set in the app.

### Backend
- Migration `c41e7a9d2b10` (after `8fb3315cb533`):
  - adds `users.email_verified` (existing users are marked verified),
  - adds the table `email_codes` (user_id, purpose, code_hash, attempts, used, expires_at, created_at).
- Codes (`app/services/email/codes.py`):
  - 6 digits from `secrets`; only an HMAC-SHA256 of them is stored (keyed with SECRET_KEY).
  - A code is valid for 10 min and allows 5 tries.
  - The next code needs a 60 s wait, with at most 5 codes per hour.
  - A new code cancels the older ones.
  - Every failure gives the same 400 `invalid_code` (wrong, expired or used code, or an unknown email).
- Email sending (`app/services/email/sender.py`):
  - `SmtpEmailSender` sends through Gmail SMTP_SSL on port 465.
  - In development without SMTP, `LogEmailSender` writes the code to the log.
  - In production without SMTP, sending fails with 503 `email_unavailable`.
  - Logs never contain the address or the code.
- Routes:
  - `register`: returns 201 `{email, verification_required, resend_after_seconds}` and no tokens.
  - `verify-email`: returns tokens.
  - `resend-verification`: always 202.
  - `forgot-password`: always 202 (it never says whether the email exists).
  - `reset-password`: sets the password, verifies the email, clears the login throttle and returns tokens.
  - `login` of an unverified user: emails a code, then returns 403 `email_not_verified`.
- Registering again with an unverified email updates the name and password and sends a new code, so a typo'd or fake sign-up can't lock the real owner out. A verified email still gives 409.
- Validation (`schemas/user.py`):
  - Email: max 254 characters, lowercased.
  - Name: 2-100 characters, letters of any script (Urdu included), with single spaces, dots, apostrophes or hyphens between them.
  - Password: 8-128 characters, with a letter and a number, and no leading or trailing space.
- New config keys (`.env.example`): `SMTP_HOST`, `SMTP_PORT`, `SMTP_USER`, `SMTP_PASSWORD`, `EMAIL_*`.
- New error codes: `email_not_verified` 403, `invalid_code` 400, `too_many_code_requests` 429 (+Retry-After), `email_unavailable` 503.
- Email texts are in 3 languages in `messages.py`.

### Flutter
- Validators now match the backend rules, with a confirm-password field and a live password checklist (`PasswordChecklist`).
- `VerifyEmailScreen` (route `/verify-email`, `VerifyEmailRouteArgs`):
  - It opens after register and after a 403 on login.
  - Typing the 6th digit verifies.
  - "Send a new code" has a countdown that follows Retry-After.
  - "Use another email" goes back to the form.
- `ForgotPasswordScreen` (route `/forgot-password`, opened from "Password bhool gaye?" on Login):
  - step 1: the email,
  - step 2: the code, a new password and its confirmation, with resend and "Change email".
  - Success signs the student in.
- New `ApiErrorType` values: `emailNotVerified`, `invalidCode`, `tooManyCodes`, `emailUnavailable`. `ApiException.retryAfterSeconds` is read from the Retry-After header.
- Login, register, resend and forgot-password send the app `language`, so the email arrives in it.

### Quality gates
- Backend: ruff, ruff format, mypy clean; 1036 tests; 100% coverage.
- Flutter: analyze clean; 248 tests; 99.1% line coverage.

### Not done / user action needed
- The user must create a Gmail App Password and set `SMTP_USER` / `SMTP_PASSWORD` in `backend/.env` and in the Vercel env.
- Neon migration and the Vercel redeploy need an explicit OK. Until then the live server and the new app don't match: the new app expects verification.

## 2026-12-07 — Solver chapter check (batch part 3)

### Decision (user)
Use both checks: an instant keyword check on the phone and an AI check on the server.
A question from the wrong chapter shows a red alert on the question field and cannot be
submitted.

### Backend
- New `app/services/ai/chapter_check.py`:
  - the 12 HSC-I units, kept in code so they are also there on Vercel, where `syllabus/`
    is not deployed;
  - `unit_for_chapter`;
  - the check prompt (`ChapterCheckPrompt`, which has no personal fields);
  - the `GeminiChapterCheck` schema: `{is_math, belongs_to_chapter, best_unit}`.
- `GeminiService.check_chapter` asks the light model first (`light_first=True` reverses the
  model order), so the primary model's quota is kept for the solve. The question is
  PII-scrubbed before it is sent.
- `SolverService.check_chapter` runs before every solve. It rejects only:
  - not maths, or
  - a "no" that points to a real, different unit.

  The rejection is 422 `question_not_in_chapter`, with `details[0] = {is_math,
  suggested_unit}`.
- An unsure or unreadable answer, a timeout (`SOLVER_CHAPTER_CHECK_SECONDS=8`) or any AI
  error lets the solve go ahead (fail open). The check can be turned off with
  `SOLVER_CHAPTER_CHECK=false`.
- `AppError` can now carry `details`, and the error handler passes them on.

### Flutter
- `lib/core/chapter_guard.dart` gives each unit strong and weak keyword signs. It blocks
  only when:
  - nothing points to the chosen unit, and
  - another unit scores at least 2.

  Ties never block, and neither do related units ({4,5}, {6,7}, {8,12}, {10,11,12}).
  Urdu-script questions are left to the server.
- Solver screen:
  - the question field shows `forceErrorText` live while typing, which also makes
    `validate()` fail, so nothing is sent;
  - a "Unit N select karein" button (`switch-chapter`) changes the chapter in one tap;
  - a server 422 shows the same alert, which clears when the question or the chapter
    changes.
- `ApiException.details` adds `suggestedUnit` and `isMath`, and there is a new
  `ApiErrorType.questionNotInChapter`.
- The solver timeout in the app is now 65 s, because the server can take about 53 s.

### Quality gates
- Backend: 1071 tests, 100% coverage.
- Flutter: 286 tests, 99.1% line coverage.
- All 7 gates pass.

## 2026-12-07 — Graphite + Electric Cyan theme (batch part 4)

### Decision (user)
A grey and black glassmorphism look that works well in both light and dark mode. The user
chose "Graphite + Electric Cyan".

### Done
- `GlassPalette` (lib/core/theme.dart):
  - Dark: background #0B0D10 -> #1C1F24, frosted grey glass #FFFFFF12, border white 14%,
    accent #22D3EE -> #0891B2, text #F3F4F6 / #9CA3AF.
  - Light: background #F2F3F5 -> #D9DCE1, smoky white glass (white 55%), text
    #0E1014 / #4B5563, accent #0E7490 -> #155E75.
  - The light accent is cyan-700 instead of #0891B2, because #0891B2 is only 2.7:1 on
    the lower grey. The new value passes WCAG AA, which a test now checks.
- New palette colours:
  - `onAccent`: near-black text on cyan in dark mode, white on teal in light mode. It
    replaces the fixed `Colors.white` on buttons, badges, avatars, the tutor bubble and
    the spinners.
  - `grid`: the background's graph-paper lines.
- Background:
  - a faint graph-paper grid with a heavier line every 5th, fading out two thirds of
    the way down. It is a static painter that is never repainted;
  - a cyan orb at the top right, a steel-grey orb at the bottom left and a faint teal
    glow in the centre.
- GlassCard: a frosted sheen (the edge highlight is blended into the top-left of the
  fill).
- The splash symbols use cyan and grey.
- Tests:
  - new palette spec checks;
  - WCAG contrast checks for text, secondary text, accent and button text in both modes;
  - the tint test was made independent of the exact red.
- Screenshots of Login, Home and the Solver alert were rendered from widget tests in both
  modes and checked by eye.

### Quality gates
- Backend: 1071 tests, 100% coverage.
- Flutter: 287 tests, about 99.2% line coverage.
- All 7 gates pass.

### Not changed
- The launcher icon is still blue (#1565C0). Regenerate it with `tool/make_icon.py` and
  `flutter_launcher_icons` if wanted.

## 2026-12-08 — Commit, Neon migration, Vercel redeploy (user-approved)
- Committed everything as 7bb0eb7 on main. All 7 gates passed (backend 1071 tests at 100%;
  Flutter 287 tests at 99.2%).
- Neon was upgraded from 8fb3315cb533 to c41e7a9d2b10 using DATABASE_URL_UNPOOLED. The
  pulled env file was deleted afterwards.
- Redeployed to Vercel production. Live smoke test:
  - the new auth routes are in /openapi.json;
  - verify-email with a wrong code gives 400 invalid_code;
  - the solver without a token gives 401.
- SMTP is not set yet, in .env or on Vercel. In production every route that sends an email
  (register, resend-verification, forgot-password) returns 503 email_unavailable, even
  before it validates the input. Login of existing (verified) users works. Next step: the
  user adds SMTP_USER and SMTP_PASSWORD on Vercel, then redeploys.

## 2026-12-09 — Launcher icon in the Graphite + Cyan theme, SMTP live

- `mobile/tool/make_icon.py` redrawn: `+ − × ÷` in cyan (#22D3EE) and white with a soft cyan glow,
  on a graphite gradient (#0B0D10 -> #1C1F24) with faint graph-paper lines and a cyan orb.
- Adaptive icon now uses a background IMAGE (`assets/icon/app_icon_background.png`) instead of a flat
  colour, and `adaptive_icon_foreground_inset: 0` (the operators already sit inside the 66% safe zone).
  `ic_launcher_background` colour set to #0B0D10.
- Regenerate: `uv run --with pillow python ../mobile/tool/make_icon.py ../mobile/assets/icon` (from
  backend/), then `dart run flutter_launcher_icons` in mobile/.
- Gmail SMTP set by the user (App Password) in backend/.env and Vercel Production; login checked.
- All 7 gates: PASS (backend 1071, 100%; Flutter 287).
- Vercel production redeployed with SMTP; live check: POST /auth/register -> 201 (real email sent to a
  `+mmtest` address of the SMTP account; that unverified test account is harmless and can be re-registered).
- Old APK deleted; new release APK `MathMentor-AI.apk` (54.7 MB) built for https://mathmentor-ai-seven.vercel.app.

## 2026-12-17 — Emoji and letter avatar replaced with the app's own icon badges

- New `mobile/lib/widgets/icon_badge.dart`: `IconBadge` (rounded-square glass tile tinted with a colour,
  glowing rim, gradient-painted icon; `filled: true` = accent-gradient hero variant), `IconLabel`
  (icon + text in one colour), `unitIcon(n)` (a different icon for each of the 12 units) and
  `stripEmoji` (cleans server text from older backends).
- Replaced: unit number circles -> unit icons; Progress stat emoji -> trophy / target / fire / notes
  badges; practice result, session summary and points pill; solver book match, Exam Tip and Board
  Exam Answer; the Settings letter avatar -> student-cap badge; empty states, error view, verify email,
  forgot password and formula cards use badges. Robot icon (smart_toy) -> sparkles (auto_awesome).
- Emoji removed from AppText and from the backend encouragement messages (messages.py).
- Tests: Flutter 292 (+5 in test/screens/icon_badge_test.dart), 99.2%; backend 1071, 100%.
  All 7 gates: PASS.
- 2026-12-18: committed cb591c0, pushed main to GitHub (also the 4 earlier local commits), Vercel
  production redeployed; live /health ok, protected routes 401 without a token.
- 2026-12-18: old APK deleted; new release APK `MathMentor-AI.apk` (54.7 MB) built with the icon badges
  for https://mathmentor-ai-seven.vercel.app.
