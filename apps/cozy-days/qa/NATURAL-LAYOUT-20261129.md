# Contextual room layout revision — 2026-11-29

User feedback on TestFlight 174: bottom clutter too dense; central table felt pasted on; rooms need natural furnishing relationships.

Local changes after build 174:
- Replace central 86%-width furniture with a rear-side 62%-width furnishing zone, leaving a side lane.
- Spread remaining items across all available floor space using deterministic clearance-aware placements. No longer clamp intersecting items into a lower strip.
- Choose at most two surface items by room-specific affinity and actual support footprint; permit an empty surface instead of forcing unrelated items onto it.
- Preserve imported stage records, token identity, ordering, values and saves. Presentation positions are shared by rendering, hit testing, obstruction and flight origins.
- Existing six furniture families cover sofa, desk, folding counter, workbench, kitchen island and garden table. This is not a complete custom-furnished illustration per level.

Verification:
- Eight actual room screenshots reviewed; contact sheet at outputs/cozy-natural-layout-review.jpg outside the repository.
- Geometry, support contact, viewport bounds and existing-save checks pass.
- Added a player-facing density regression: fewer than half of stage 8 items may be in the bottom third, both diagonal floor regions remain usable, furniture leaves a side lane.
- All 160 actual-kernel campaign replays passed; 140 previous paths were replaced and validated. Details: qa/evidence/polish-20261129/report.json.
- Release requested after TestFlight 1.0.0 (174); publishing this revision through Build iOS.
