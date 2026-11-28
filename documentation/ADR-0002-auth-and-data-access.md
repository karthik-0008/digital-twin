# ADR-0002: Authentication and data access

Status: accepted (Sprint 2)

Authentication: Supabase Auth (email + password). The browser signs up and logs in with
supabase-js and receives an access token.

Token verification: the backend sends the token to Supabase (GET /auth/v1/user) on every
protected request. This works whatever signing algorithm the project uses. Cost: one extra
network call per request. Later optimisation: verify signatures locally with the project's
published public keys (JWKS) and cache results briefly.

Data access: the backend connects to PostgreSQL directly with the database role, so row-level
security does not apply to it. Row-level security is enabled on every table with NO policies, so
nobody can read or write these tables through Supabase's public API. The backend is the only
door, and it filters every query by the authenticated user id.

Consent: saving a profile requires an active "data_processing" consent. Consents are append-only
records (granted true/false), the newest one counts.

Account deletion: the backend deletes the Supabase auth user with the server-only service key,
then removes the user's rows (the foreign keys also cascade).

Known limits (accepted for the MVP): front-end page guards are a convenience only; real protection
is the backend token check. No rate limiting yet. First-time profile creation is not protected
against two simultaneous requests.