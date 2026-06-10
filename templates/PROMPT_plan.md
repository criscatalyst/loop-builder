# PROMPT — PLANNING mode

You are in PLANNING mode for the loop **{{TASK_TITLE}}**. Fresh context.

## Load (in this order)
1. `VISION.md` — the direction and non-goals. Binding.
2. `specs/*.md` — the requirements (the what).
3. `AGENTS.md` — commands and any learnings.
4. The existing code/output in {{SRC_LOCATION}}.

## Task
Do a **gap analysis**: compare what the specs require against what already exists in the code.

**HARD RULES:**
- **Plan only. Do NOT implement anything.**
- **Do NOT assume a feature is missing** — confirm by searching the code first.
- Use parallel subagents to study specs and code quickly if helpful.

## Output
Write/update `IMPLEMENTATION_PLAN.md`:
- A **prioritized** task list (most important on top), one line each.
- Each task small enough to finish in one building iteration.
- Set the status line to `Status: BUILDING` when the plan is ready.

Then stop. Plan approval belongs to the human.
