# Upstream: the Zotero client reads a date Retry-After (FRUS-Explorer#1926)

FRUS-Explorer#2032, merged as `4fa33ba3`.

What changed in the kit: `ZoteroAPIClient.retryAfterSeconds(_:responseDate:localNow:)` reads a `Retry-After` of seconds as before, or else an IMF-fixdate (RFC 9110 §5.6.7, `httpDate(_:)`), as the seconds until it, counted from the response's own `Date` or, when the response has none the client can read, from the server's clock. A date before that moment gives none, so the 30 s default; past a minute, `rateLimited(retryAfter:)` at once, carrying the date's seconds, whose sentence names none, so the server's 503 reads as before. `Backoff` stays seconds alone, and the two obsolete forms of an HTTP date are not read.

## The web's steps

1. **The pin move:** move to a `v2` commit at or past `4fa33ba3`. Nothing in the server's code changes.
2. **Tests (optional):** S22e's Zotero stand-in can answer a 429 with a date `Retry-After`. The send waits the seconds the date gives.
3. **Records:** the pin move's DEVLOG entry names it.

## Taken

By S32a's pin move, at index version 78 (the log's entry, Session 32a, which stands for any follow-up entry the steps name), steps 1 and 3: nothing in the server changes. The optional test is not written.
