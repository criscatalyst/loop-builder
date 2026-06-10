# Spec — healthz

> The what, not the how. Behavioral outcomes only.

## Required outcome
A `GET /healthz` route returns HTTP 200 and a JSON body `{"status":"ok"}`. It must not require authentication and must respond in under 50ms with no external calls.

## Acceptance criteria (verifiable)
- [ ] `GET /healthz` returns status code 200.
- [ ] Response body is exactly `{"status":"ok"}` (Content-Type: application/json).
- [ ] A test exists that asserts both, and `pytest -q` passes.

## Edge cases / constraints
- The route must be reachable without any header or token.

## Out of scope for this topic
- Dependency/DB health checks (that's a later task in the plan).
