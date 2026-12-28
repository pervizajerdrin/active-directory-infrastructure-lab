# Test matrix — [project name]

Keep failed checks and their successful retests as separate rows. Do not overwrite a failure with its retest — both are part of the record.

| # | Test | Expected result | Actual result | Status | Evidence |
|---|---|---|---|---|---|
| 1 | | | | Pass / Fail / Open / Not tested | |
| 1b | (retest of #1, if applicable) | | | Pass (retest) | |

## Status definitions

- **Pass** — the expected result was observed.
- **Fail** — the expected result was not observed. Keep the row; add a `b` row for the retest rather than editing this one.
- **Open** — a known issue that was not resolved during testing.
- **Not tested** — explicitly out of scope. Do not conflate with Pass.
