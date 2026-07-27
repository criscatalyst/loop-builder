# 🔁 loop-builder

> A Claude Code skill that builds the **harness** for a long task *before* running it — so you design the loop once and only **verify the output**, instead of babysitting every step.

Stop prompting your agent one step at a time. Define a **goal** and a **verifiable done-condition**; `loop-builder` scaffolds a file-based loop on disk (vision, specs, plan, prompts, engine), runs a planning pass, asks for **one** approval, then loops autonomously until the work clears your requirements — and hands you back a diff plus the proof it passed.

This is **loop engineering**: the leverage moves from the quality of a single prompt to the design of the system that prompts, runs, and *verifies* the agent.

> Works on **a single machine**. No special infrastructure, no second computer. The only dependency for unattended runs is the `claude` CLI and a git repo.

---

## Why

For the last couple of years we prompted agents one task at a time, driving every step by hand. The shift: you build a loop that handles discovery → planning → work → checking → iterating until the goal is met. One human role remains — **stay the engineer**: you design the boundaries and verify the result. You don't sit *in* the loop, you sit *on* it.

The hard-won lesson from people running these at scale: an unbounded "open" loop with a loose standard becomes a slop machine. So `loop-builder` builds a **closed** loop by default — a bounded path with an eval-gate at each step that runs on a normal budget and gets better every pass.

---

## How it works

```
INTERVIEW (4-5 questions)
      │
SCAFFOLD loops/<slug>/  +  PLANNING  →  IMPLEMENTATION_PLAN.md
      │
   ┌──┴── GATE 1: you approve VISION + PLAN     ← the "design"
   │
BUILDING loop (autonomous: maker → verifier → commit, one task per pass)
      │
   ┌──┴── GATE 2: you verify the output (diff + eval results)   ← the "verify"
```

Only two moments need you: **approve the plan**, then **verify the output**. Everything in between is autonomous.

### The harness (files on disk)

A powerful loop doesn't live in the context window — it lives in **files** that every iteration reloads into a *fresh* context. That's what keeps the model in its "smart zone" and lets the loop run for hours without context rot.

| File | Role | Changes mid-run? |
|---|---|---|
| **VISION.md** | The compass: why the task exists, direction, and **non-goals**. Every agent re-reads it each pass. | **No** |
| **specs/*.md** | The *what*: requirements per topic, as behavioral outcomes — no implementation detail. | Rarely |
| **IMPLEMENTATION_PLAN.md** | The prioritized task list. Generated in planning. Live status. | **Yes** (each pass) |
| **AGENTS.md** | The operational *how*: build/test/lint commands + learnings. <60 lines. | Yes (append learnings) |
| **PROMPT_plan.md / PROMPT_build.md** | The loop instructions for each mode. | No |
| **loop.sh** | The bash engine that drives it all. | No |

### The four principles that make it work

1. **Fresh context every pass** — one task per iteration keeps the model sharp; no context rot.
2. **Backpressure beats direction** — wrong output is rejected automatically by tests/lint/build, so the agent self-corrects before committing.
3. **Maker/verifier split** — a separate verifier checks the work, because models skew positive grading themselves.
4. **Ratchet** — every mistake becomes one line in `AGENTS.md`, traceable to a real failure. The harness hardens over time.

### VISION.md — the part that keeps agents aligned

`VISION.md` is the constitution every agent reloads on every iteration so the whole loop steers toward the same north. It does **not** change during a run (the *plan* changes, the *vision* doesn't). Its most important section is **Non-goals** — explicit boundaries are what stop a loop from drifting into slop. Division of labor: the **vision** sets the boundaries, the **specs** set the requirements, the **plan** sets the order, **AGENTS.md** sets the commands, and the **backpressure** (tests) is the judge.

---

## Install

`loop-builder` is a standard [Claude Code](https://claude.com/claude-code) skill — a folder with a `SKILL.md`.

**Option A — clone into your skills folder:**
```bash
git clone https://github.com/<you>/loop-builder.git ~/.claude/skills/loop-builder
```

**Option B — project-local skill:**
```bash
git clone https://github.com/<you>/loop-builder.git .claude/skills/loop-builder
```

Then in Claude Code just say **"build a loop for X"** or **/loop-builder**. Confirm it's registered with `/skills`.

**Requirements:** the `claude` CLI on your PATH (for unattended `loop.sh` runs) and a git repository in your project (each iteration commits a checkpoint).

---

## Quickstart

In Claude Code, in your project:

```
build a loop to add a /healthz endpoint to my API.
done = `pytest -q` passes and `curl localhost:8000/healthz` returns 200.
```

The skill will:
1. Ask a couple of clarifying questions (non-goals, run mode).
2. Scaffold `loops/healthz-endpoint/` with the harness files.
3. Run planning → show you the plan.
4. On your "go", loop the build until the tests pass.
5. Hand you the diff + the passing test output to verify.

To run the build loop unattended yourself:
```bash
cd loops/healthz-endpoint
./loop.sh build 15
```

---

## Engines

`loop-builder` picks the right engine for the task; all of them work on one machine.

| Task shape | Engine |
|---|---|
| **Anything, unattended, single machine** (default) | `loop.sh` — a bash `while` loop feeding `PROMPT_build.md` to `claude -p` until the plan is `DONE`. Zero extra deps, and it [waits out usage limits](#surviving-usage-limits) instead of dying on them. |
| **Long overnight closed loop** | The official **ralph-wiggum** plugin: `/ralph-loop "<task>… output DONE when finished" --max-iterations N --completion-promise DONE`. Install with `/plugin install ralph-wiggum@claude-plugins-official`. |
| **Interactive, watch it live** | The skill runs the loop steps directly via subagents (a maker + a separate verifier) so you can watch the first runs while you build trust. |
| **Recurring heartbeat** (triage, digests, nightly builds) | Your OS scheduler runs `loop.sh` on a timer: `cron`/`launchd` on macOS/Linux, **Task Scheduler** on Windows, or a `tmux` session. No second machine needed. |

### Running a recurring loop on one machine (cron example)
```cron
# every night at 02:00, run the build loop and log it
0 2 * * *  cd ~/myproject/loops/nightly-cleanup && ./loop.sh build 10 >> loop.log 2>&1
```

---

## Surviving usage limits

The failure mode that ruins unattended runs: you start a loop before bed, it burns through your plan's quota at 1am, and the whole thing sits dead until you wake up. Hours of window wasted.

`loop.sh` handles it. When the CLI reports an exhausted limit, the loop reads the reset time out of the error message, sleeps until then, and **retries the same task without consuming an iteration**. Your iteration budget pays for work, not for waiting.

If the reset time can't be parsed — or parses to something implausible, more than `LOOP_SANE_WAIT_H` away — it falls back to a short blind wait and tries again. Being wrong that way costs one extra retry; trusting a misread clock token would cost you the night.

| Variable | Default | Purpose |
|---|---|---|
| `LOOP_NOTIFY_CMD` | — | Command invoked as `"$LOOP_NOTIFY_CMD" "<message>"` on pause, resume, completion, and give-up. Wire it to Telegram, Slack, ntfy, or `terminal-notifier`. Failures are ignored by design: a broken notifier must never kill a loop. |
| `LOOP_MAX_WAIT_H` | `24` | Total hours the loop may spend waiting across the whole run. Past it, the loop stops and notifies instead of sleeping forever. |
| `LOOP_BLIND_WAIT_M` | `30` | Wait applied when the reset time is unreadable. |
| `LOOP_SANE_WAIT_H` | `6` | Any parsed wait longer than this is treated as a misparse. |

```bash
export LOOP_NOTIFY_CMD=~/bin/notify.sh     # optional
cd loops/my-task && ./loop.sh build 20
```

A two-line notifier is enough to get pings on your phone:

```bash
#!/usr/bin/env bash
# ~/bin/notify.sh — receives the message as $1
curl -s -d "$1" ntfy.sh/my-loop-topic >/dev/null || true
```

Every event is timestamped into `loops/<slug>/loop.log`, so when you come back you can see exactly when the loop stalled and when it picked up again.

---

## Guardrails

The loop is autonomous, not reckless. Even unattended:

- **Irreversible/external actions** (deploy, push to prod, send email/DM, delete) → the agent stops and asks. Never auto.
- **Backpressure, not faith** — nothing is "done" until the verify commands pass. Green-but-broken is rejected.
- **Escape hatch** — stuck twice on the same task → it marks `BLOCKED`, moves on, and reports at handback.
- **Checkpoints** — every iteration commits to git, so any pass is revertible.
- **Stay the engineer** — read the diffs. The comfortable posture (rubber-stamping loop output) is the dangerous one. Watch for *comprehension debt*: code shipping faster than you understand it.

---

## Repository layout

```
loop-builder/
├── SKILL.md                 # the skill Claude Code loads
├── README.md                # this file
├── LICENSE
└── templates/               # copied into loops/<slug>/ at scaffold time
    ├── VISION.md
    ├── spec.md
    ├── IMPLEMENTATION_PLAN.md
    ├── AGENTS.md
    ├── PROMPT_plan.md
    ├── PROMPT_build.md
    └── loop.sh
```

See `examples/` for a filled-in loop.

---

## Credits & further reading

The patterns here stand on the shoulders of the people who named and proved them:

- **Shann Holmberg** — "what is agent looping" (open vs closed looping, fleet looping)
- **Peter Steinberger** — "design loops that prompt your agents" / OpenClaw
- **Addy Osmani** — [Loop Engineering](https://addyosmani.com/blog/loop-engineering/) & [Agent Harness Engineering](https://addyosmani.com/blog/agent-harness-engineering/)
- **Boris Cherny** (Claude Code, Anthropic) — "I have loops running that prompt Claude"
- **Geoffrey Huntley** — the [Ralph Wiggum technique](https://ghuntley.com/ralph/); the [Ralph Playbook](https://claytonfarr.github.io/ralph-playbook/) by Clayton Farr
- **Anthropic** — the official [`ralph-wiggum` plugin](https://github.com/anthropics/claude-code/tree/main/plugins/ralph-wiggum)

## License

MIT — see [LICENSE](LICENSE).
