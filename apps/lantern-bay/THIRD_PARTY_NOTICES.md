# Third-party notices

Original application code, documents and generated/procedural project assets follow the repository root license. Public visibility is not a grant of an open-source license. No competitor APK, program source, artwork or audio is included.

- Godot Engine 4.4.1 is MIT licensed. The custom Web shell derives from the official export template and retains its license header. See `legal/Godot-LICENSE.txt` and `legal/Godot-COPYRIGHT.txt`. Engine binaries are not included in this source delivery.
- BayText, BayJP, BayKR, BayTC and BayRanks are renamed, static subsets of Noto fonts under SIL Open Font License 1.1. All five original OFL texts are retained in `assets/fonts/`. See the font source manifest and provenance reports for sources and hashes.
- Runtime game code does not include the original TriPeaks NEUE implementation. QA numeric fixtures identify their captured-reference provenance; they are not runtime code or art. The lexical report does not provide a legal opinion.
- OpenCC was used offline for the Traditional Chinese draft. It is not a runtime dependency and its code is not bundled. Other translations are project drafts, not claims of native-language editorial review.
- ImageGen outputs were created for this project. The asset manifest identifies file hashes and generation records; it does not claim that each rank/suit combination was separately illustrated or promise exclusive intellectual-property status.


## iOS share adapter

SharePlugin v4.0 by Cengiz, MIT, upstream commit 27172d6092f32c8f33e52e67af00752a92c9c93f; built for Godot 4.4.1. License retained in ios/plugins/SharePlugin.LICENSE. Source: https://github.com/cengiz-pz/godot-ios-share-plugin/releases/tag/v4.0 . The upstream v4 completion signal means the share sheet was presented, so this app treats it as opened, not proof of successful delivery. No StoreKit integration is included. Signed iOS runtime validation remains pending.
