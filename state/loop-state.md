# Loop State

This file is durable memory for recurring agent runs. Keep entries concise, evidence-based, and useful to the next run.

## Current Objective

- Objective: Create a notifier that sends BA0276 flight updates to an ntfy.sh topic every 5 minutes with destination distance and status, then stops after landing.
- Success condition: Workspace contains a runnable notifier, local sample verification passes, and live operation only requires caller-supplied ntfy topic plus flight data API key.
- Owner: loop agent
- Last updated: 2026-06-27T03:16:46Z

## Backlog

| ID | Task | Evidence | Success condition | Risk | Status |
| --- | --- | --- | --- | --- | --- |
| LOOP-002 | Validate live BA0276 provider payload with real credentials | Live Aviationstack call was not run because no `AVIATIONSTACK_API_KEY` was available in the workspace | `python3 ba0276_ntfy.py --once --dry-run` returns 0 with live data and plausible status/distance | Provider schema/rate limits may differ from assumptions | open |
| LOOP-003 | Configure actual ntfy topic and long-running scheduler | User did not provide `NTFY_TOPIC`; script is not installed as a service | Notifier runs every 300s and ntfy subscriber receives push messages until landing | Public ntfy topic names are guessable unless user chooses a private topic | open |

## In Progress

| ID | Task | Agent | Started | Notes |
| --- | --- | --- | --- | --- |

## Completed

| ID | Task | Completed | Verification | Notes |
| --- | --- | --- | --- | --- |
| LOOP-001 | Implement standalone BA0276 ntfy notifier | 2026-06-27T03:16:46Z | `python3 -m py_compile ba0276_ntfy.py test_ba0276_ntfy.py`; `python3 -m unittest test_ba0276_ntfy.py`; `python3 ba0276_ntfy.py --once --dry-run --sample-json sample-ba0276-flight.json` all exited 0 | Added `ba0276_ntfy.py`, `README.md`, `sample-ba0276-flight.json`, and `test_ba0276_ntfy.py`. Defaults to 300s polling, ntfy.sh, BA0276/BA276, and LHR destination coordinates. Stops on `landed` or `arrived`. |

## Verification Log

| Timestamp | Task | Command or check | Result | Notes |
| --- | --- | --- | --- | --- |
| 2026-06-27T03:16:46Z | LOOP-001 | `python3 -m py_compile ba0276_ntfy.py test_ba0276_ntfy.py` | pass | Syntax/import compile check |
| 2026-06-27T03:16:46Z | LOOP-001 | `python3 -m unittest test_ba0276_ntfy.py` | pass | 4 unit tests passed |
| 2026-06-27T03:16:46Z | LOOP-001 | `python3 ba0276_ntfy.py --once --dry-run --sample-json sample-ba0276-flight.json` | pass | Printed BA0276 active notification with 901 nm / 1670 km to LHR |

## Open Risks

| ID | Risk | Evidence | Mitigation | Owner |
| --- | --- | --- | --- | --- |
| RISK-001 | Live flight data not verified | Workspace has no `AVIATIONSTACK_API_KEY`, and network/API credentials were not supplied | Run one live dry-run with the key before scheduling | user |
| RISK-002 | ntfy delivery not verified | Workspace has no target `NTFY_TOPIC`, and sending to an arbitrary topic would be externally visible | Set a private topic and run one `--once` non-dry-run test | user |
| RISK-003 | BA0276 destination assumed as LHR | Script defaults to London Heathrow coordinates for distance; live provider arrival IATA is used as label, but provider does not guarantee destination coordinates | Override `DEST_NAME`, `DEST_LAT`, and `DEST_LON` if today's operation differs | user |

## Next Run Recommendation

- Recommended action: Supply `AVIATIONSTACK_API_KEY` and `NTFY_TOPIC`, then run `python3 ba0276_ntfy.py --once --dry-run` followed by one real ntfy send if the dry-run looks correct.
- Why now: The code path is locally verified; the remaining unknowns are external credentials, live provider response shape, and push delivery.
- Suggested template: verifier
