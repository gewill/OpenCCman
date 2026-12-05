# Changelog

All notable changes to OpenCCman are documented in this file.

The format is based on [Keep a Changelog](https://keepachangelog.com/en/1.1.0/).
Versions follow the app's marketing version, independently of the embedded
OpenCC version and Xcode Cloud build number.

Unreleased changes target the application's `develop` branch. Historical entries
below are reconstructed from repository snapshots; unverified App Store release
dates are intentionally omitted. Intermediate 1.0.x changes without release tags
are grouped with the later 1.1 source snapshot rather than assigned release dates.

## [Unreleased]

## 2.4


### Added

- The interface now supports Taiwan and Hong Kong Traditional Chinese and
  Japanese. The previous Traditional Chinese preference keeps the Taiwan
  interface. In Japanese, online help and the privacy policy open in Japanese.

- Choose a conversion by source and target standard, as on the OpenCC web
  converter: Simplified Chinese, OpenCC Traditional, Taiwan Traditional and
  Hong Kong Traditional. Swap exchanges the two and leaves the texts as they
  are; the result notes the changed settings until the next conversion.
  Conversions between OpenCC, Taiwan and Hong Kong Traditional are new
  (`t2tw`, `t2hk`, `tw2t`, `hk2t`). Targets without an OpenCC configuration
  are dimmed, and regional phrases are offered between Simplified Chinese and
  Taiwan or Hong Kong Traditional
  ([#305](https://github.com/gewill/OpenCCman/issues/305)).
- Settings › Show OpenCC Configuration Names shows the configuration, such as
  `s2twp`, under the conversion options. It is off by default.
- Convert Japanese kanji between old forms (Kyūjitai) and modern forms
  (Shinjitai) in the source and target settings. For example, `舊字體を學ぶ`
  becomes `旧字体を学ぶ`. [#306](https://github.com/gewill/OpenCCman/issues/306)
- **Compare Configurations** previews a draft or a selected passage of up to
  16 KiB of UTF-8 text with all 16 configurations. Previewing and choosing a
  configuration are free and use no daily conversions. Click Convert to apply
  it to the draft under the usual allowance.
  [#309](https://github.com/gewill/OpenCCman/issues/309)
- **Text from Image** reads text from a PNG, JPEG or HEIC file. Review and
  edit the recognized text before sending it to the workspace for conversion.
  [#30](https://github.com/gewill/OpenCCman/issues/30)
- **Conversion History** is off by default. Turn it on to save the source,
  result and settings of successful workspace conversions on this device.
  Restore an entry, delete it or clear the list. The app keeps up to 20
  entries within 10 MiB total and removes expired entries after seven days
  when it runs. [#28](https://github.com/gewill/OpenCCman/issues/28)

### Changed

- Saved conversion settings carry over unchanged, except OpenCC Traditional
  with Taiwan Idiom, which becomes Taiwan Traditional with Taiwan phrases
  (`s2twp`): the phrases are the same, and a few variant characters differ.
  What's New explains the change.
- On iPhone, the conversion settings card names a choice that is not a
  preset, such as Taiwan Traditional → Simplified Chinese · Taiwan Idiom,
  instead of Custom.
- On iPadOS 18 and later, the conversion settings sheet is page-sized, so
  every option fits in portrait.
- On Mac, shortcut settings explain how the system alert volume affects sounds
  you may hear when replacing selected text.
- After an interrupted large-file or batch conversion on Mac, the workspace
  can show where to check for temporary text in Finder. Dismissing the notice
  clears the saved path. [#217](https://github.com/gewill/OpenCCman/issues/217)
- Mac Services help explains how to use Import TXT when a large selection
  times out or the original file’s trailing spaces need to be preserved.
  [#22](https://github.com/gewill/OpenCCman/issues/22)

### Fixed

- On Mac, Services and shortcuts can deliver text to a hidden or minimized
  workspace. When a read-only selection cannot be replaced, the conversion
  shortcut brings the result back to the workspace. The global shortcut
  setting now survives a restart.
- Typing in a large document on Mac avoids repeated whole-document comparisons.
- Large-file and batch conversions can write new output files on exFAT and
  FAT32 volumes.
- On iPhone and iPad, dismissing a stopped file task keeps its notice from
  reopening automatically.
- The Simplified and Traditional Chinese help and privacy links now open the
  corresponding language pages. The online help button uses the selected
  language.

## [2.3] - 2026-11-19

Released on the App Store for iOS/iPadOS and macOS as 2.3 (65), built from
`0fca3a2893161fc08c17e9fe3a0fb142090d5a4a`. The minimum systems remain
iOS/iPadOS 15 and macOS 12; the homepage allowance remains 12 conversions per day.

### Added

- Show Differences highlights what changed between the source and the result
  after a successful conversion. Previous Difference and Next Difference move
  both selections together (⌘⇧D shows or hides the differences; ⌘⌥⇧[ and
  ⌘⌥⇧] move). It is off by default, clears after an edit or a settings change
  until the next conversion, and is not shown for documents that are too large,
  for example over 50,000 characters per side or with more than 5,000
  differences. Copy, share and export stay plain text
  ([#27](https://github.com/gewill/OpenCCman/issues/27)).
- On Mac, Pro converts up to 100 TXT files at once: choose File › Batch Convert
  TXT Files… (⌘⇧O) or drop two or more files onto a window, then choose an
  output folder. Each file up to 1 GiB is saved there as a new file with the
  current settings; originals are not changed and clashing names are numbered.
  Files that are not TXT, larger than 1 GiB or listed twice are skipped with a
  reason, and a failed file does not stop the rest. Batch conversion does not
  use the daily allowance; without Pro the Pro prompt appears
  ([#25](https://github.com/gewill/OpenCCman/issues/25)).
- On iPhone and iPad, Convert Chinese Text in the Share sheet converts text
  shared from other apps with a preset chosen in the extension, which keeps the
  last choice. The result can be copied, shared or returned to apps that accept
  it. It is free, does not use the daily allowance and accepts up to 10 MiB
  ([#29](https://github.com/gewill/OpenCCman/issues/29)).
- When converting to Simplified Chinese, Source Standard (OpenCC, Taiwan or
  Hong Kong) selects t2s, tw2s or hk2s, and Taiwan sources can also convert
  regional phrases (tw2sp). Saved settings keep converting with t2s. Services
  and the global shortcut use the same settings
  ([#303](https://github.com/gewill/OpenCCman/issues/303)).

### Changed

- Hong Kong regional phrases: Traditional Chinese with the Hong Kong standard
  and HongKong Idiom now converts with s2hkp (Hong Kong characters and phrases)
  instead of Hong Kong characters with Taiwan phrases, and Simplified Chinese
  from a Hong Kong source can convert regional phrases (hk2sp). Saved settings
  that used these combinations produce different output after the update
  ([#304](https://github.com/gewill/OpenCCman/issues/304)).
- On Mac, the Convert global shortcut replaces the selection again in the
  sandboxed app: it copies the selection, converts it and pastes the result
  back without opening the main window. The paste is cancelled if the app,
  input, clipboard or selection changes, and the clipboard is restored. In
  terminals, OpenCCman shows the original and the result instead. Read-only
  text is shown the same way; outside Chrome and Firefox an input method or
  clipboard tool that reads the clipboard first can hide a refused paste, so
  the help suggests Open Selected Text for it. The result window comes to the
  front even when macOS declines to activate OpenCCman.
- The converted text stays on the clipboard for 1.5 seconds after pasting,
  so a slow app does not paste the restored clipboard, and it is not offered
  to other devices through Universal Clipboard.
- Shortcut failures and successes appear as a brief notice that VoiceOver
  reads; failure notices are on by default and success notices off, each
  switchable in Settings > Global Shortcut. A missing Accessibility permission
  always shows the permission prompt.
- On Mac, Settings > Global Shortcut adds a Replace Selected Text card: in
  apps that support Services, Convert Chinese Text with OpenCCman replaces a
  selection without Accessibility permission, and Open Keyboard Settings opens
  the system settings where a Services shortcut can be assigned.
- On macOS 27, the app calls the permission Device Control and Data Access
  (设备控制和数据访问, 裝置控制和資料取用), as System Settings does; earlier
  systems keep the Accessibility name.
- Traditional Chinese wording now uses 輔助使用 for the Accessibility
  permission before macOS 27 and 拷貝 for Copy, matching macOS.
- The Feedback page uses support@gewill.org for the shown address, the copy
  button and the mail link; the X/Twitter and Xiaohongshu entries are removed.

### Fixed

- On Mac, sheets such as What's New and the large-file panel follow the in-app
  text size, and a single TXT file dropped from Finder keeps its file name.
- Short Chinese labels in segmented options, such as OpenCC標準, stay
  horizontal when there is room
  ([#324](https://github.com/gewill/OpenCCman/issues/324)).
- On Mac at 150% text, page titles are no longer covered by the back button,
  and the permission row wraps between words
  ([#334](https://github.com/gewill/OpenCCman/issues/334)).

### Development

- SwiftyOpenCC exposes all 16 official OpenCC configurations (OpenCC 1.4.2 is
  unchanged); the app uses them for Hong Kong phrases
  ([#302](https://github.com/gewill/OpenCCman/issues/302)).
- Dependencies: RevenueCat and RevenueCatUI 5.78.0 → 5.103.0, KeyboardShortcuts
  2.4.0 → 3.1.0, IQKeyboardManager 6.5.16 → 8.0.3, ColorfulX 5.8.3 → 6.2.1
  (fixes a thread lock in the Pro gradient) and SwiftUI Introspect 26.0.0 →
  27.1.0. Real purchases and restores with the new RevenueCat are not verified
  yet ([#14](https://github.com/gewill/OpenCCman/issues/14),
  [#71](https://github.com/gewill/OpenCCman/issues/71)).

## [2.2] - 2026-11-01

Version 2.2 was built by Xcode Cloud as Build 63, from source
`15390dde4b7f70a97c174259ebd945c5a81647bf`. Both platforms were approved
and manually released on 2026-11-01; storefront propagation can take time.
See the [release record](docs/release/launch-2.2-20261101.md).
The minimum systems remain iOS/iPadOS 15 and macOS 12; the homepage
allowance remains 12 conversions per day.

### Added

- Enable Pro on iPhone and iPad to convert one UTF-8 TXT file larger than
  10 MiB and up to 100 MiB directly to a file chosen in the system save panel.
  The file body does not enter the editor or replace the current draft/result,
  and homepage conversions are not used. Conversion runs in the foreground and
  stops safely when the app moves to the background or the device locks. A
  completed result survives a cancelled save or an app restart until it is
  saved or deleted. Drag and drop and the ordinary editor remain limited to
  10 MiB ([#256](https://github.com/gewill/OpenCCman/issues/256)).
  Signed-device acceptance on iPhone passed; iPad, peak memory and the full
  corpus matrix are still being verified in
  [#260](https://github.com/gewill/OpenCCman/issues/260).

### Changed

- On iPhone, the workspace now follows the actual window size instead of the
  device type, so wide windows and both iPhone Duo screens can use the side-by-
  side layout while keeping the same editors, draft and selection. Primary
  actions, back and close moved into the system navigation bar
  ([#279](https://github.com/gewill/OpenCCman/issues/279),
  [#280](https://github.com/gewill/OpenCCman/issues/280)).
- The Pro prompt on iPhone and iPad uses a system alert; a pending file error
  is shown after the Pro prompt or Pro page closes instead of being lost.
- The menu bar icon on Mac is shown by default for people who never changed
  the setting; an explicit on/off choice is kept
  ([#274](https://github.com/gewill/OpenCCman/issues/274)).
- Settings switches use the updated shadow style.

### Fixed

- On Mac, ⌘, and ⌘P open Settings and Pro even when More is in the toolbar
  overflow menu; repeated commands keep the reading position.
- Long import hints wrap in narrow Mac windows, and the English menu title no
  longer truncates on iPhone at the largest supported text size.
- The workspace panes keep their height after returning from Settings or Pro.
- Each new window starts at the home screen, and a completed file result stays
  retryable when the window that exported it closes.

### Development

- Add disabled development candidates for experimental TXT conversion above
  100 MiB and up to 1 GiB on iPhone/iPad, and up to 8 GiB on Mac, with
  confirmation for every file. Neither is enabled in this release
  ([#268](https://github.com/gewill/OpenCCman/issues/268),
  [#269](https://github.com/gewill/OpenCCman/issues/269)).

## [2.1] - 2026-10-01

Version 2.1 was built by Xcode Cloud as Build 60, from source
`da526f03f5f9d49df3edfbc4ef9c5c37c49d36fe`. Both platforms were approved
and manually released on 2026-10-01; storefront propagation can take time.
See the [release record](docs/release/launch-2.1-20261001.md).
The application still supports iOS/iPadOS 15 and macOS 12.

### Added

- Enable Pro on Mac to convert one UTF-8 TXT file larger than 10 MiB and up to
  1 GiB directly to a user-selected output, with progress and cancellation.
  The file body does not enter the editor or replace the current draft/result.
  The ordinary editor workflow and iPhone/iPad file limit remain 10 MiB;
  batch conversion is not supported ([#52](https://github.com/gewill/OpenCCman/issues/52),
  [#226](https://github.com/gewill/OpenCCman/pull/226)).
- Add the free Convert Chinese Text action to Shortcuts on iOS/iPadOS 16 and
  macOS 13 or later. It returns converted text using one of four presets,
  accepts at most 10 MiB of UTF-8 text, and does not change an open workspace
  or consume the homepage daily allowance ([#26](https://github.com/gewill/OpenCCman/issues/26)).
- Add confirmed one-tap Clear Source. Confirmation removes the current source,
  result and export snapshot, cancels stale work, and retains conversion
  configuration and daily usage ([#246](https://github.com/gewill/OpenCCman/issues/246)).

### Changed

- New workspaces start with empty source text. The previous sample is available
  through an explicit example action ([#245](https://github.com/gewill/OpenCCman/issues/245)).
- Update the app icon and launch mark, including system-supported dark, clear
  and tinted icon appearances. The brief launch transition respects Reduce
  Motion and is skipped with VoiceOver ([#251](https://github.com/gewill/OpenCCman/issues/251)).

### Fixed

- Before global-shortcut replacement, recheck the selected text and editable
  target. If the target cannot be confirmed, retain the converted result in
  OpenCCman for manual copying instead of replacing a changed selection
  ([replacement guard](https://github.com/gewill/OpenCCman/commit/2c6e631)).

## [2.0]

The application source at `2f782714103d68b4972bee93e47bda8cafee1959`
produced Xcode Cloud Build 56 for iOS and Mac. Both 2.0(56) versions were
published on 2026-09-28; the US, UK and Taiwan storefront catalogs subsequently
returned 2.0. The minimum systems are iOS 15 and macOS 12, and the homepage
limit remains 12 daily conversions. See the [2.0 release record](docs/release/launch-2.0-20260928.md)
and [Build 56 validation](docs/validation/build-56/README.md) for the exact
source, distribution and remaining acceptance boundaries.

### Added

- Mac windows start at a recommended 1024 × 768 pt when no valid saved frame
  exists, retain native frame history, and fit the available display. The root
  content minimum remains narrow at 300 × 360 pt, plus the system titlebar
  ([#57](https://github.com/gewill/OpenCCman/issues/57)).
- Customer Center in Settings: RevenueCatUI on iOS 15+, with purchase status,
  explicit restore and support on native macOS. Purchase updates share
  one policy that preserves cached Pro access on failure or cancellation ([#71](https://github.com/gewill/OpenCCman/issues/71)).
- An optional Launch at Login switch in Mac Settings, visible on macOS 13 and
  later. It is hidden on macOS 12, where the system API is unavailable
  ([#119](https://github.com/gewill/OpenCCman/issues/119)).
- Internal: isolated StoreKit transaction tests and Pro access/quota regressions;
  a separate local Debug scheme leaves normal archives free of test products ([#70](https://github.com/gewill/OpenCCman/issues/70)).

- Adaptive conversion workspace: independent per-window layout choices, macOS
  and iPad horizontal/vertical panes, an inspector or settings sheet, pane-size
  controls and keyboard alternatives. Narrow windows temporarily stack the panes
  without overwriting the chosen layout ([#45](https://github.com/gewill/OpenCCman/issues/45)).
- iPhone stacked workspace with a conversion settings sheet and a single action
  area that remains reachable above the software keyboard. Recommendations hide
  while typing; source and result use the same window model.

- Four common presets: Simplified Chinese, OpenCC Traditional, Taiwan Standard
  with idioms, and Hong Kong Traditional. Advanced options remain available and
  other combinations display as Custom ([#2]).
- Import or drop one UTF-8 TXT file, including files with a BOM, up to 10 MiB.
  Export the latest successful result as UTF-8 without a BOM to a system-selected
  location, using the source filename when available ([#2]).
- Cancel controls for homepage conversion and file import. Cancellation prevents
  late results from replacing the current text; it does not forcibly interrupt
  an already executing native conversion ([#2]).
- Native What’s New cards in English, Simplified Chinese and Traditional Chinese.
  The 2.0 cards cover the adaptive workspace, presets, TXT files, and reliable
  cancellation. A supported marketing version is shown automatically once, can
  be reopened in Settings, and is recorded only when actually presented. Shared
  window ownership and presentation guards defer the cards during conversion,
  import and other app presentations ([#35]).
- Internal: isolated checks for conversion, file handling, quota reservations,
  pasteboard ownership, What’s New state and localization, integrated into the
  app's GitHub Actions regression workflow ([#1], [#2], [#35]).
- Internal: a weekly upstream coordinator on the repository's default `main`
  branch prepares separately reviewed SwiftyOpenCC and application dependency
  PRs. It records sources and validation evidence and supports ignored rollback
  candidates; see the [upstream sync guide].

### Changed

- On iPhone, place the normal Convert action in the source pane header so a
  full-width bottom bar no longer covers the result reading area. Keep the
  single action above the keyboard and keep Cancel pinned while conversion is
  running; accessibility text sizes put the action on its own row ([#50](https://github.com/gewill/OpenCCman/issues/50)).

- Conversion segments stack when the available width cannot fit complete words
  at the current text size, and return to rows when space allows. The inspector's
  preset label sits above its menu to keep narrow sidebars readable
  ([#49](https://github.com/gewill/OpenCCman/issues/49)).

- Size complete custom controls by platform: Mac icon/text buttons and segments
  default to 28pt, primary actions to 32pt, and iPhone/iPad controls to 44pt.
  Shadows and padding stay inside that envelope; larger text can grow naturally.
  Segment seams remain clickable, and the Mac pane divider uses a 16pt drag band.
  See the [measurements and before/after captures](docs/validation/control-sizing/README.md).

- Keep the reading position anchored to text characters when macOS workspace
  panes reflow, instead of reusing a pixel offset that can jump to later paragraphs.

- Recommendations now participate in scrolling content instead of covering the
  editor. Dynamic Type layouts and settings/action touch targets have been
  improved; settings dismissal continues blocking What’s New until completion.
  See the [adaptive workspace validation record](docs/validation/adaptive-workspace/README.md)
  for completed checks and remaining device/accessibility acceptance.

- Remove unused button styles and their dedicated preview, plus the unused
  VisualEffects package, project references and in-app license entry. The other
  14 dependency pins remain unchanged ([#38](https://github.com/gewill/OpenCCman/issues/38)).
- Pin Neumorphic to the stable 2.4.1 release. Use iPerfman-style joined conversion
  segments with inset tracks, dividers and accent-filled selections; adopt the
  library's switch, circular loading and card APIs. Picker labels follow the
  app language and use a vertical layout at accessibility text sizes.
  See the [control adoption audit](docs/NEUMORPHIC_CONTROLS.md) for retained system
  controls and validation boundaries.
- Upgrade the embedded OpenCC core from 1.2.0 to 1.4.2 through the compatible
  SwiftyOpenCC fork. Existing option meanings remain available; updated
  dictionaries can change conversion output ([#5]).
- Pin SwiftyOpenCC to the exact validated revision
  `6eded293f5c84c064f332cbc2832391165c82dda` in both the project and
  `Package.resolved`, keeping the other dependencies locked ([#32]).
- Read imported files in the background with a bounded size check. macOS uses
  the user-selected file read/write entitlement, and security-scoped access is
  released after use ([#2]).
- Reserve the daily homepage allowance across windows before starting work.
  Success consumes the reservation; failure or cancellation releases it. Work
  finishing after midnight belongs to its start day, and Pro conversions remain
  exempt ([#2]).
- Internal: require same-version official CLI evidence for engine candidates
  and exercise the sync promotion and rollback flow with isolated Git fixtures
  ([#9]).

### Fixed

- External Mac entry points request a native workspace window after all windows
  have closed, coalescing concurrent reopen requests and restoring minimized
  windows ([#19](https://github.com/gewill/OpenCCman/issues/19)).

- Conversion settings sheets follow the app's selected language on Mac, iPad
  and iPhone, including when the system uses another language
  ([#75](https://github.com/gewill/OpenCCman/issues/75)).

- Preserve phrase boundaries, leading/trailing blank lines and earlier text
  when converting large inputs. Reuse converters and publish a completed result
  once instead of repeatedly rebuilding the visible result ([#1]).
- Release conversion models, reject repeated starts and stale task results,
  and deliver macOS conversion requests to the intended window. Requests received
  without a ready window are retained for a later window ([#1]).
- Preserve all representations of saved pasteboard items and avoid restoring
  over a newer user copy during the macOS shortcut workflow ([#1]).
- Purchase the package associated with the selected product card, keep cached
  Pro status when entitlement lookup fails, and restore purchases only after an
  explicit user action ([#1]).
- Keep the current draft after a failed or oversized import. Preserve line
  endings, blank lines, Emoji, combining characters and embedded U+0000 through
  the file and compatible engine paths ([#2], [#5]).
- Include the fork's native handle cleanup and byte-length bridge, preventing
  handle leaks and U+0000 truncation ([#5], [engine migration]).
- Correct the engine resource bundle layout used by iOS signing, resolving the
  Xcode Cloud archive blocker. Both platform archives and internal TestFlight
  actions subsequently passed in build 44 ([#32], [#33]).
- Keep reopened What’s New cards in the app's current language, and prevent
  delayed review requests from competing with an already presented system sheet
  ([#35]).

## [1.2]

Source baseline: `cc8c7e8`, the last application commit before the 1.3 work.
The marketing version was set to 1.2 in [the version update][version 1.2].

### Changed

- Update Swift Package dependencies, including SwiftUI Introspect 26.

### Fixed

- Split large input into chunks and add conversion progress reporting to address
  UI stalls ([large-text baseline]). This implementation was subsequently replaced
  by the 1.3 correction above because chunk boundaries could change phrases and
  lose text or blank lines.

## [1.1]

Source snapshot: `v1.1-macOS`. This is the next repository release tag after
`v1.0-macOS`; it also contains the untagged 1.0.x maintenance described below.

### Added

- macOS Services for converting selected Chinese text or opening it in the app.
- Configurable global shortcuts for converting or opening selected text, an
  optional menu bar icon, and an in-app Convert menu command with Command-T.
- Help and localized service names for the macOS selection workflows.

### Changed

- Earlier 1.0.x maintenance included remembered conversion options and migration
  from Glassfy to RevenueCat for purchases ([saved options], [purchase migration]).

### Fixed

- Restore the shortcut recorder's delete control and remove conflicting shortcuts
  from menu bar buttons ([shortcut recorder], [shortcut conflicts]).

## [1.0]

Source snapshot: `v1.0-macOS`.

### Added

- SwiftUI text conversion interface for iOS, iPadOS and macOS using OpenCC.
- Simplified/traditional targets, regional character variants and Taiwan idiom
  options, with source and result text views.
- Settings, language selection, help, open-source information and a lifetime Pro
  purchase option.

[Unreleased]: https://github.com/gewill/OpenCCman/compare/v2.0...develop
[2.0]: https://github.com/gewill/OpenCCman/compare/cc8c7e83215261d94b272e354bf2b03c522e4c8c...v2.0
[1.2]: https://github.com/gewill/OpenCCman/compare/v1.1-macOS...cc8c7e83215261d94b272e354bf2b03c522e4c8c
[1.1]: https://github.com/gewill/OpenCCman/compare/v1.0-macOS...v1.1-macOS
[1.0]: https://github.com/gewill/OpenCCman/tree/v1.0-macOS
[#1]: https://github.com/gewill/OpenCCman/pull/1
[#2]: https://github.com/gewill/OpenCCman/pull/2
[#5]: https://github.com/gewill/OpenCCman/pull/5
[#9]: https://github.com/gewill/OpenCCman/pull/9
[#32]: https://github.com/gewill/OpenCCman/pull/32
[#33]: https://github.com/gewill/OpenCCman/pull/33
[#35]: https://github.com/gewill/OpenCCman/pull/35
[engine migration]: https://github.com/gewill/SwiftyOpenCC/pull/1
[upstream sync guide]: https://github.com/gewill/OpenCCman/blob/main/docs/upstream-sync.md
[version 1.2]: https://github.com/gewill/OpenCCman/commit/de925d1
[large-text baseline]: https://github.com/gewill/OpenCCman/commit/cc8c7e83215261d94b272e354bf2b03c522e4c8c
[saved options]: https://github.com/gewill/OpenCCman/commit/61b0401
[purchase migration]: https://github.com/gewill/OpenCCman/commit/4061dac
[shortcut recorder]: https://github.com/gewill/OpenCCman/commit/a05ca05
[shortcut conflicts]: https://github.com/gewill/OpenCCman/commit/7c76a12
