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
- Reusable components
- Every modal bottom sheet goes through `showAppSheet` (`lib/src/features/shared/app_sheet.dart`), never `showModalBottomSheet` directly: it lifts the sheet above the keyboard and caps its height. A sheet with a text field keeps its handle and header outside a `Flexible(SingleChildScrollView(...))`. A fixed footer (submit, save) lives in the body as `Column[Expanded(scroll view), footer]`, never in `bottomNavigationBar`, which the keyboard covers. Enforced by `test/architecture/sheets_go_through_app_sheet_test.dart`.
- iOS 26 glass language: the native tab bar shrinks while the content scrolls down, so every header sits on the page background (no tinted header strip). A tab's root page uses `LargeTitleSliverAppBar` (`lib/src/features/shared/large_title_app_bar.dart`), in a `CustomScrollView`, or a `NestedScrollView` when it has a `TabBar`. A list under the glass bar ends with `MediaQuery.paddingOf(context).bottom` of extra padding so its last item clears the bar. Content under a pinned header fades out through `SoftTopEdge` (`lib/src/features/shared/soft_top_edge.dart`), with `overlap` set to the folded header height (`LargeTitleSliverAppBar.foldedHeight`) in a `NestedScrollView`. What is pinned under a header (the home search, the tabs of a tab page) follows the native tab bar through `ScrollFold` (`lib/src/features/shared/scroll_fold.dart`): it folds on scroll down and comes back on scroll up, while the title bar stays.
- Good loading, empty, and error states
- Avoid generic scaffold look
- Keep visual quality high enough for launch confidence

## Screen quality checklist
- Does the screen have a single dominant action?
- Is the hierarchy obvious in 3 seconds?
- Are empty and error states useful?
- Is the mobile layout clean?
- Is spacing consistent with the system?
