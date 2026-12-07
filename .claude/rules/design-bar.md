# Design Principles

## Product design goals
- Calm, modern, premium-feeling mobile experience
- Strong hierarchy and spacing
- Clear, trust-building screens
- No clutter
- Reusable patterns

## UX principles
- Optimize for the main job to be done
- Make the next action obvious
- Keep booking flows step-by-step
- Use progressive disclosure
- Reduce cognitive load

## Visual principles
- Consistent design tokens
- One brand color, the same teal in both themes: deep teal `#0B7563` in light (white text on it), mint `#6FE8CC` in dark (ink text on it, `onFill`). Navy is ink (titles, text), never a button.
- At most one filled action per screen, in the brand color; everything else is outlined or text. The rest are state colors only.
- Success green means something is done (a check, the Terminée status, a confirmation after the fact). It is never a button fill, a call to action or a role tint: client and provider modes share the brand color. Enforced by `test/architecture/success_is_a_state_test.dart`.
- A status badge is a tinted pill without an outline, so it never reads as a control.
- Anything that asks before acting (confirmation, a name or a reason to type, a notice to read) goes through `showConfirmSheet` or `showTextSheet` (`lib/src/features/shared/confirm_sheet.dart`): title, what will happen, one filled action (error color when destructive), a way back. The sheet owns its text field. No Material dialog anywhere: enforced by `test/architecture/confirmations_go_through_confirm_sheet_test.dart`.
- A page's bottom action bar is a `GlassFooter` (`lib/src/features/shared/glass_footer.dart`) with `extendBody: true` on the Scaffold and the list padded by `MediaQuery.paddingOf(context).bottom`, never a solid block with a top border.
- Reusable components
- Every modal bottom sheet goes through `showAppSheet` (`lib/src/features/shared/app_sheet.dart`), never `showModalBottomSheet` directly: it lifts the sheet above the keyboard and caps its height. A sheet with a text field keeps its handle and header outside a `Flexible(SingleChildScrollView(...))`. A fixed footer (submit, save) lives in the body as `Column[Expanded(scroll view), footer]`, never in `bottomNavigationBar`, which the keyboard covers. Enforced by `test/architecture/sheets_go_through_app_sheet_test.dart`.
- iOS 26 glass language: the native tab bar shrinks while the content scrolls down, so every header sits on the page background (no tinted header strip). A tab's root page uses `LargeTitleSliverAppBar` (`lib/src/features/shared/large_title_app_bar.dart`), in a `CustomScrollView`, or a `NestedScrollView` when it has a `TabBar`. A list under the glass bar ends with `MediaQuery.paddingOf(context).bottom` of extra padding so its last item clears the bar. Content under a pinned header fades out through `SoftTopEdge` (`lib/src/features/shared/soft_top_edge.dart`), with `overlap` set to the folded header height (`LargeTitleSliverAppBar.foldedHeight`) in a `NestedScrollView`. What is pinned under a header (the home search, the tabs of a tab page) follows the native tab bar through `ScrollFold` (`lib/src/features/shared/scroll_fold.dart`): it folds on scroll down and comes back on scroll up, while the title bar stays.
- Controls follow the native glass tab bar: a choice between a few values (tabs of a page, price mode, notification audience) is a `CapsuleTabBar` or `CapsuleChoice` (`lib/src/features/shared/capsule_segments.dart`), never a Material `TabBar` or `SegmentedButton`; header pills use `capsuleTrack`, a selection uses `capsuleLens` (neutral lens, brand-color label). Buttons, chips and search fields are capsules (theme `StadiumBorder`), checkboxes are rounded and brand-filled (theme), a toggle is an `AppSwitch` (`lib/src/features/shared/app_switch.dart`), in the brand color, never success green.
- Good loading, empty, and error states: a list screen uses `EmptyStateView` (`lib/src/features/shared/empty_state_view.dart`) for empty, `EmptyStateView.error` for a load failure with retry, and `ListLoadingPlaceholder` while loading, so they read the same everywhere.
- A listing is an « annonce » (EN listing) in every string; « service » is the work done.
- Every route is declared with `appRoute` (`lib/src/app/app_route.dart`), never a bare GoRoute: go_router does not recognize the material_ui app and would drop the slide and the iOS swipe back.
- Avoid generic scaffold look
- Keep visual quality high enough for launch confidence

## Screen quality checklist
- Does the screen have a single dominant action?
- Is the hierarchy obvious in 3 seconds?
- Are empty and error states useful?
- Is the mobile layout clean?
- Is spacing consistent with the system?
