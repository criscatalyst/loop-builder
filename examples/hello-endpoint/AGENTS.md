# AGENTS.md — Add /healthz endpoint

> Operational how. <60 lines. Ratchet: each line earned by a real failure or hard constraint.

## Loop engine
loop.sh  (bash, single machine). Alternative: /ralph-loop for an overnight run.

## Commands (backpressure / eval-gate)
- Build:  (none — interpreted)
- Test:   pytest -q
- Lint:   ruff check .
- Run:    uvicorn app.main:app --port 8000  (then: curl -s localhost:8000/healthz)

## Where the code / output lives
app/  (FastAPI app; router in app/main.py, tests in tests/)

## Operating rules (ratchet — append one failure at a time)
- Surgical changes. Nothing out of scope (see VISION non-goals).
- Irreversible/external actions → confirm with the human, never auto.
- One task per iteration. Validate BEFORE committing.

## Learnings (discovered during the loop)
- (none yet)
