# Example — hello-endpoint

A filled-in loop showing the harness shape `loop-builder` generates, for the goal:
*"Add a `GET /healthz` endpoint, done = tests pass and it returns 200 locally."*

Files here are the **scaffold + planning output** (before building runs):

- `VISION.md` — compass + non-goals (the boundaries)
- `specs/healthz.md` — the behavioral requirement
- `IMPLEMENTATION_PLAN.md` — prioritized tasks (test-first), `Status: BUILDING`
- `AGENTS.md` — the verify commands (`pytest -q`, `ruff check .`) and where code lives

The `PROMPT_plan.md`, `PROMPT_build.md`, and `loop.sh` are identical to the ones in
[`../../templates/`](../../templates/) — copy them in to run a real loop:

```bash
cp ../../templates/PROMPT_*.md ../../templates/loop.sh .
chmod +x loop.sh
./loop.sh build 10     # loops until Status: DONE or 10 iterations
```

Each iteration: pick one task → implement → run the verify commands → commit → next.
You review the final diff + the passing test output. That's the whole point: you verify
the result, you don't drive every step.
