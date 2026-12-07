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
8. **Character Sides Export & Exact Anchor Patch (`export_screen.dart`)**
   - *Error:* Earlier heuristic widget-tree regexes failed with `AssertionError` before inspecting `export_screen.dart`, and calling `_buildUpdatedScript()` blindly would have saved filtered sides blocks over the full screenplay.
   - *Fix:* Read `export_screen.dart` directly, patched exact string anchors, saved metadata via `baseScript = _buildUpdatedScript()` before applying `overrideBlocks` in memory only, and matched `_ExportTile` neutral container styling.
9. **Unescaped `$2` Inside `const SnackBar` (`export_screen.dart`)**
   - *Error:* `missing_identifier` and `invalid_constant` at line 271 because `r'''...'''` wrote unescaped `$2` into a single-quoted Dart `const` string.
   - *Fix:* Escaped the literal dollar sign as `\$2` and verified with `flutter analyze`.
10. **Stacked Import FAB & Explicit Formatted vs. Plain Text Import Dialog (`project_hub_screen.dart`)**
   - *Change:* Moved the Import button out of the top AppBar into a stacked secondary FAB directly above `+ New Script` (with distinct `heroTag`s and `148px` bottom list padding), opening a clear choice dialog (`Formatted Screenplay` vs. `Plain Text (Auto-Format)`).
11. **One-Time 5-Minute Pro Preview, Landscape Import Dialog & PDF Baseline Line Grouping**
   - *Fix:* Updated `MonetizationService` to persist `hasUsedPreview` for a single 5-minute trial per install and properly set `_isLifetimePro = true` on IAP unlock; added `scrollable: true` to the `Import Script` `AlertDialog` to eliminate the 27px landscape overflow; replaced per-`ET` newlines in `_parsePdfContentStream` with `(pageIndex, y)` baseline clustering (`±2.5pt`) sorted by X-coordinate so words on the same PDF line reassemble cleanly.
12. **Crisp Vector In-App Logo (`DraftLineLogoMark`) & `1024×1024` Android Adaptive Icons**
   - *Fix:* Replaced the downscaled `32×32` raster asset in `ProjectHubScreen` and `StudioIntroScreen` with a native-DPI `CustomPainter` vector badge (`DraftLineLogoMark`) with cleaner proportions and unobstructed `CourierPrime` `INT.` typography; regenerated `draftline_icon_c.png` at `1024×1024`, rebuilt all `mipmap-*` launcher PNGs, and added an Android `mipmap-anydpi-v26` adaptive icon with a `60%` safe-zone `432×432` foreground layer.
13. **CTM Graphics-State Tracking, Page-Ordered Streams & TJ Kerning Spacing in PDF Import**
   - *Fix:* Added 2D affine CTM matrix stack tracking (`q`, `Q`, `cm`) and full text matrix (`Tm`, `Td`, `TD`, `TL`, `T*`, `'`, `"`) resolution so top-down and `cm`-positioned PDFs resolve to canonical top-to-bottom coordinates; grouped `/Contents` streams by `/Type /Page` object so multi-page PDFs never interleave; inserted word spaces on negative `[...] TJ` kerning offsets (`<= -120`) and horizontal X-gaps.
14. **Tactile Project Hub Cards & Borderless Editor Element Tabs**
   - *Refinement:* Updated Project Hub script cards with a `54×68` rounded studio cover thumbnail (`Icons.movie_creation_outlined` + corner brass rivet), `12px` card radius, and wider internal padding; removed the six rectangular outlines from `_ElementButton` in `EditorScreen` in favor of clean borderless monochrome icon-over-label tabs with a solid ink pill on the active element.
15. **Title Banner Extraction, Page Footer Stripping & Soft-Wrap Paragraph Joining in Auto-Format**
   - *Fix:* Updated `_smartAutoFormatScreenplayText` to strip running `Page X of Y` footers, lift leading document title banners (e.g., `The Night Ferry - Unformatted Plain Text Sample`) into Fountain `Title:` metadata, normalize `INT./EXT` and `CUT TO BLACK.` transitions, and join soft-wrapped lines within Action and Dialogue paragraphs into single `ScriptBlock` entries.
16. **Per-Font `/Widths` & Proportional Glyph Advance Metrics in PDF Import**
   - *Fix:* Replaced the fixed `0.52 * fontSize` glyph advance approximation in `_parsePdfContentStream` with PDF `/BaseFont` and inline/indirect `/Widths` extraction, calibrated proportional/monospace glyph width metrics, and `Tc`/`Tw` spacing operators so wide letters (`M`, `m`) no longer trigger false mid-word spaces and narrow letters (`i`, `t`, `l`) no longer swallow inter-word spaces.
17. **Release Signing Pipeline (`.aab` & `.apk`), Restore Purchases & AdMob Build Hooks**
   - *Release Readiness:* Updated `AndroidManifest.xml` label to `DraftLine`, configured `key.properties` release signing and `admobAppId` placeholder in `build.gradle.kts`, added `restorePurchases()` in `MonetizationService` + `ProjectHubScreen`, and configured GitHub Actions to output signed `app-release.aab` and `app-release.apk` artifacts.
18. **Industrial Monochrome & Cinema Crimson Rebrand + Geometric Split-Margin Icon**
   - *Visual Identity:* Replaced warm beige/gold tints and the `INT.` filmstrip icon with Studio White (`#FAFAFA`), Pure Carbon (`#09090B`), Zinc Hairline (`#E4E4E7`), and Cinema Crimson (`#DC2626`), and regenerated all Android launcher mipmaps plus `app/assets/icon/draftline_play_512.png`.
