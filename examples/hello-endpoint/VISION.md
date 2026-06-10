# Add /healthz endpoint — Vision

> The compass of the loop. Every agent re-reads this on every iteration. It does not change mid-run.

The API exposes `GET /healthz` that returns HTTP 200 with `{"status":"ok"}`, covered by a passing test and verified to run locally.

## Direction
- **Priority (now):** a working, tested health endpoint.
- **Next:** include a dependency check (DB reachable) in the payload.
- **Long-term:** wire it into the deploy readiness probe.

## Principles (governance / tradeoffs)
- Surgical changes: touch only the routing + one test.
- Verify with concrete proof, never "green but broken".
- Match the existing handler style; no new framework or dependency.

## Done-condition (global)
The loop is finished when: `pytest -q` passes AND `curl -s localhost:8000/healthz` returns `{"status":"ok"}` with HTTP 200.

## Non-goals — what we will NOT do (roadmap guardrail, not law)
- No auth/rate-limiting on this endpoint.
- No refactor of the existing router.
- No new dependencies. No unrequested extra work.
