# Implementation Plan — Add /healthz endpoint

> Generated in PLANNING mode. Live status. Status only, not a diary.

## Status: BUILDING

## Tasks (descending priority)
- [ ] Add a failing test `tests/test_healthz.py` asserting 200 + `{"status":"ok"}`.
- [ ] Add the `GET /healthz` route in `app/main.py` to make the test pass.
- [ ] Run `ruff check .` and fix any lint in the touched files.

## Done

## BLOCKED
