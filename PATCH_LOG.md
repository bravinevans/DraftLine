# DraftLine — Architecture & Patch Regression Ledger

## 1. Locked Product & Tier Invariants (Do Not Break)
- **Offline-First Storage:** Persist app state and scripts via `path_provider` + `dart:io` JSON files (`ScriptRepository`, `draftline_pro_state.json`, `draftline_intro_seen_v1.flag`). Never introduce `shared_preferences` (not in `app/pubspec.yaml`).
- **Free Tier (Ad-Supported):**
  - Unlimited offline writing, Focus Mode, Scene Navigator, Find & Replace, Breakdown Tagging, WGA Revision Mode.
  - **Hollywood PDF** export (rewarded ad via `monetization.authorizePdfExport()`).
  - **Fountain (`.fountain`)** export (rewarded ad via `monetization.authorizePdfExport()`).
  - **Smart Auto-Format on Import:** Only triggers when `_looksLikeFormattedScreenplay()` detects unformatted plain text in an imported `.pdf` or `.txt`; already-formatted screenplays open immediately with zero prompts.
- **DraftLine Pro Studio ($2 One-Time Lifetime / 15-Min Timed Preview):**
  - Zero ads on all exports.
  - **Final Draft (`.fdx`)** export (strictly Pro-only, no ad fallback).
  - **Character Sides PDF** export (strictly Pro-only, filters script to scenes containing the selected character).
  - **Beat Board / Corkboard**, **Draft Snapshots**, **Smart Auto-Format Paste**, **Shooting Script Scene Locking (4A, 4B)**, and **Custom PDF Watermarks**.
- **Branding & UI:**
  - Concept C 4x supersampled anti-aliased rounded 35mm sprocket + `INT.` icon (`app/assets/icon/draftline_icon_c.png` + Android `mipmap-*` launcher icons).
  - Keep `EditorScreen` AppBar uncluttered so the full `DraftLine` title never truncates; Focus Mode lives in the Tier 2 Studio subheader when inactive and in the AppBar only when active.

---

## 2. Error & Regression Log (Root Causes & Verified Fixes)
1. **`Screenplay.fromJson` `JsonCodec` Collision (`screenplay_core/lib/src/models/screenplay.dart`)**
   - *Error:* `The operator '[]' isn't defined for the type 'JsonCodec'` when referencing `json['scenesLocked']`.
   - *Fix:* Matched the factory parameter name dynamically (`map['scenesLocked']`) instead of `json`.
2. **`app/pubspec.yaml` `flutter:` Key Collision**
   - *Error:* `While parsing a block collection, expected '-'` because `s.replace("flutter:\n", ...)` matched `flutter:` under `dependencies:` above `sdk: flutter`.
   - *Fix:* Target top-level `\nflutter:\n` at column 0 when registering `assets/icon/`.
3. **Missing `shared_preferences` & `MonetizationService.authorizePdfExport` Signature**
   - *Error:* `uri_does_not_exist` for `shared_preferences` and `extra_positional_arguments` when calling `authorizePdfExport(context)`.
   - *Fix:* Replaced `shared_preferences` with `path_provider` + `dart:io` JSON/flag files and called `widget.monetization.authorizePdfExport()` with zero positional arguments.
4. **PDF Import Tofu / Glyph Boxes (`[x]`) & `endstream` Boundary Bug (`project_hub_screen.dart`)**
   - *Error:* Exported PDFs imported as `[x]` glyph boxes because Dart's `pdf` package subsets `CourierPrime` with Identity-H 2-byte Glyph IDs, and `indexOf('stream')` matched inside `endstream`.
   - *Fix:* Built a postfix PDF content-stream scanner + indirect object `/ToUnicode` CMap parser (`beginbfchar` / `beginbfrange`) with `zlib.decode` for `/FlateDecode` streams, skipping `'stream'` occurrences preceded by `'end'`.
5. **Studio Intro Landscape Overflow (`studio_intro_screen.dart`)**
   - *Error:* `BOTTOM OVERFLOWED BY 52–82 PIXELS` on horizontal/landscape viewports.
   - *Fix:* Wrapped slide bodies in `LayoutBuilder` + `SingleChildScrollView` + `ConstrainedBox`.
6. **Smart Upload Format Detection Anchor (`project_hub_screen.dart`)**
   - *Error:* Regex searched for `final x = _extractPlainTextFromPdfBytes(...)` while `content` was pre-declared as `String content;`.
   - *Fix:* Hooked `_maybeAutoFormatImportedText(content)` right before `final fallbackTitle = file.name` so both `.pdf` and `.txt` uploads pass through format detection cleanly.
7. **Character Sides Filtered PDF Export (`export_screen.dart`)**
   - *Patch:* Added character extraction (normalizing `(V.O.)` / `(CONT'D)` extensions), scene-level filtering, and Pro-only `Character Sides PDF` export card in `ExportScreen`.
