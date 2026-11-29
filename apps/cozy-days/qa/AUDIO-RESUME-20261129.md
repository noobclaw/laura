# iOS foreground audio recovery — 2026-11-29

Reported: sound effects disappear after backgrounding and returning.

The old implementation resumed only suspended AudioContexts and scheduled notes before resume completed. The new channel handles interrupted/suspended states, replaces closed contexts, waits for running state before scheduling, and retries on foreground events and pointer gestures. iOS sends a cozy-resume event on native foreground entry. Muted/hidden pages and feedback older than 350 ms are discarded.

Validation: 100/100 source tests pass, including six audio lifecycle regression tests; production JS bundle compiles. Generated build output was not committed: the signing workflow rebuilds it with its own installed dependencies. No rules, values or art were changed by this fix.

Limitation: automated checks simulate AudioContext state changes; physical iPhone background/foreground and phone-call interruptions still require device validation with the new TestFlight build.
