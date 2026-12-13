# Incident <YYYY-MM-DD>: <short title>

| | |
|---|---|
| **Date** | <YYYY-MM-DD> (Sunday break-fix lab / real) |
| **Duration** | <detected → resolved, minutes> |
| **Severity** | <SEV1-4> |
| **Detected by** | <alert name / me noticing / healthchecks.io> |
| **Time to detect / diagnose / fix** | <x> / <y> / <z> min |

## Summary
<2–3 sentences: what broke, who/what was affected, how it was fixed.>

## Impact
<What stopped working, for how long. Numbers if possible: error rate, latency, SLO budget burned.>

## Timeline (WIB)
| Time | Event |
|---|---|
| 10:00 | Chaos experiment `<name>` started |
| 10:03 | Alert `<name>` fired |
| 10:12 | Root cause found: <...> |
| 10:15 | Fix merged, ArgoCD synced |

## Root cause
<The real cause, not the symptom. Use "5 whys" if helpful.>

## What went well / what didn't
- 👍 <...>
- 👎 <...>

## Action items
- [ ] <prevention, e.g. add readiness probe, alert on X> (owner, due)

## STAR version (for interviews)
- **Situation:** ...
- **Task:** ...
- **Action:** ...
- **Result:** <number>
