# AGENTS.md — {{TASK_TITLE}}

> The operational *how*. <60 lines. Ratchet: every line traceable to a real failure or a hard constraint.
> NOT a changelog or progress file (that's IMPLEMENTATION_PLAN.md).

## Loop engine
{{ENGINE}}   <!-- loop.sh | /ralph-loop | subagents (Task tool) | OS scheduler -->

## Commands (backpressure / eval-gate)
- Build:  {{BUILD_CMD}}
- Test:   {{TEST_CMD}}
- Lint:   {{LINT_CMD}}
- Run:    {{RUN_CMD}}

## Where the code / output lives
{{SRC_LOCATION}}

## Operating rules (ratchet — append one failure at a time)
- Surgical changes. Nothing out of scope.
- Irreversible/external actions (deploy, push to prod, email/DM, delete) → confirm with the human, never auto.
- One task per iteration. Validate BEFORE committing.

## Learnings (discovered during the loop)
<!-- The agent appends gotchas/conventions discovered here, so later iterations benefit. -->
