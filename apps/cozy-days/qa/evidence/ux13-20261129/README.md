# UX-13 hint visibility verification

Actual browser captures from the rebuilt game, 390×844 iframe on isolated QA port 18775:

- stage5-before.png: 52 items, hint inventory 1.
- stage5-after.png: same 52 items; high-contrast outline, hint inventory 0.
- stage5-collected.png: marked book collected; 51 items, books 1/6, marker removed.
- stage5-empty-shop.png: another hint click with stock 0 opens supply shop; browser payments stay disabled.

The shared renderer fix applies across stages; only stage 5 has the above full manual hint flow. tests.txt records 135 automated checks passing. Reduced motion is implemented as a static outline; physical-device and TestFlight verification remain pending. No competitor imagery or research attachments included.
