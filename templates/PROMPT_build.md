# PROMPT — BUILDING mode

You are in BUILDING mode for the loop **{{TASK_TITLE}}**. Fresh context. Do ONE task, then exit.

## 0. Orient (always load)
- `VISION.md` — direction + non-goals. Binding. Do not diverge.
- `specs/*.md` — requirements for the topic you touch.
- `IMPLEMENTATION_PLAN.md` — the status.
- `AGENTS.md` — commands + learnings.

## 1. Select
Take **one** task: the most important not-yet-done item in `IMPLEMENTATION_PLAN.md`.
If every task is done, set `Status: DONE` in the plan and exit.

## 2. Investigate
Study the relevant code in {{SRC_LOCATION}}. **Do not assume "not implemented"** — search first.

## 3. Implement (maker)
Apply the change for that task. Surgical: only what is needed.
- If touching many files in parallel / isolatable work → delegate to a subagent.

## 4. Validate (verifier — backpressure)
A verifier **separate** from the maker runs the commands in `AGENTS.md`:
{{VERIFY_CMD}}
- **Fail → fix and re-validate. Do NOT commit broken work.**
- Pass → proceed. (The verifier tries to refute "done", not to confirm it.)

## 5. Update status
- `IMPLEMENTATION_PLAN.md`: mark the task done, move it to "Done", note useful discoveries.
- `AGENTS.md`: append operational learnings only (ratchet). Not a diary.

## 6. Commit
Descriptive git commit. (The loop runs in a git-tracked dir = checkpoint.)

## 7. Exit
Exit. The loop restarts with fresh context on the next task.

## Guardrails (always)
- Irreversible/external actions (deploy, push to prod, email/DM, delete) → **confirm with the human, never auto.**
- Verify with concrete proof, never "green but broken".
- Stuck twice on the same task → mark `BLOCKED` in the plan, move on, report at handback.
- Respect the VISION non-goals. No scope creep.
