# {{TASK_TITLE}} — Vision

> The compass of the loop. Every agent (orchestrator + subagents) re-reads this on EVERY iteration.
> **It does not change during the run.** The PLAN changes, the VISION does not. If the direction changes, stop the loop and rewrite this file deliberately.

{{MISSION_ONE_LINER}}
<!-- One sentence: what must be true at the end, and for whom.
     e.g. "The API exposes GET /things returning JSON, tested and running locally." -->

## Direction
- **Priority (now):** {{PRIORITY}}
- **Next:** {{NEXT}}
- **Long-term:** {{LONG_TERM}}

## Principles (governance / tradeoffs)
<!-- Rules every agent follows. -->
- Surgical changes: touch only what the task needs.
- Verify with concrete proof, never "green but broken".
- {{PRINCIPLE_3}}
- {{PRINCIPLE_4}}

## Done-condition (global)
The loop is finished when: {{DONE_CONDITION}}
<!-- Objective and verifiable by the commands in AGENTS.md. -->

## Non-goals — what we will NOT do (roadmap guardrail, not law)
<!-- THE PART THAT PREVENTS SLOP. Explicit boundaries. -->
- {{NON_GOAL_1}}
- {{NON_GOAL_2}}
- No unrequested extra work. No out-of-scope refactors.
