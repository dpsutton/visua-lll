# Visual design

Reference: Dan's mb-env Workbench (`~/projects/vibe/core-utils/mb-env/desktop`, SwiftUI). visua-lll should look like its sibling: dark, calm, a roomy sidebar of named rows with a status dot, content in bordered panels. Dark only for now (decision D11).

## Palette (same values as mb-env's `Palette`)

```swift
enum Palette {
    static let canvas  = Color(red: 0.075, green: 0.086, blue: 0.105)   // main background
    static let sidebar = Color(red: 0.060, green: 0.069, blue: 0.085)   // sidebar background
    static let panel   = Color(red: 0.105, green: 0.120, blue: 0.143)   // cards, selected row, panels
    static let line    = Color.white.opacity(0.08)                      // 1 pt borders and dividers
    static let accent  = Color(red: 0.47, green: 0.84, blue: 0.73)      // mint: live dot, selection, badges
    static let muted   = Color(red: 0.55, green: 0.60, blue: 0.66)      // secondary text
}
```

Text: primary `Color.white.opacity(0.92)`, secondary `Palette.muted`. Status colours: live `Palette.accent`; connecting or reconnecting `.yellow`; offline `.red`; needs login `.orange`. Urgent priority mark `.red`.

## Window

- `.preferredColorScheme(.dark)` on the root view; `.windowStyle(.hiddenTitleBar)` so content runs under the traffic lights; minimum size 1060 x 660, default 1280 x 800.
- Root is a plain `HStack(spacing: 0)`: sidebar (fixed width 264), a 1 pt `Palette.line` rule, then the detail on `Palette.canvas`. No `NavigationSplitView` and no `List`: their system styling fights this look and squeezes the rows.

## Sidebar (width 264, padding 20, top padding 44 to clear the traffic lights)

1. Header: an accent-coloured SF Symbol (`square.stack.3d.up.fill`, about 22 pt), then "visua-lll" in `.headline`, and under it "LLL BOARDS" in 9 pt semibold, tracking 1.5, muted.
2. Section label: "BOARDS" in 10 pt semibold, tracking 1.5, muted, with the board count right-aligned.
3. Rows in a `ScrollView` + `VStack(spacing: 6)`. Each row is a `Button` with `.buttonStyle(.plain)`, padding 12, corner radius 8:
   - leading: SF Symbol `rectangle.split.3x1`, muted, 18 pt wide
   - middle, leading-aligned, spacing 3: the board name in `.callout` semibold, up to two lines, never truncated to a letter; then one caption line in muted: "2 in progress · 1 in review"; then, only when bots are active, a caption line with the `cpu` symbol and the bot names
   - trailing: when waiting-for-me > 0, the number in a capsule (accent fill, `Palette.sidebar` text, caption bold); otherwise the 7 pt status dot
   - selected: `Palette.panel` fill and a 1 pt `Palette.accent.opacity(0.16)` stroke. Unselected: clear. Hover is optional.
4. Footer pinned to the bottom: a `Palette.line` rule, then two caption lines in muted: the server count and number of boards live ("1 server · 2 of 2 live"), and the lll path's last component with the target version.

## Detail

- Padding 24, top padding 28.
- Header: board name in `.title2` semibold; beside it the connection as small muted text ("Live", "Offline: network_error", …); under it nothing else yet.
- Columns: a horizontal `ScrollView`; each column 280 wide, spacing 14. Column header: the state name in 10 pt semibold uppercase, tracking 1.5, muted, with the count; a `Palette.line` rule under it.
- Cards: `Palette.panel` fill, corner radius 9, 1 pt `Palette.line` stroke, padding 12, spacing 8 between cards.
  - line 1: emoji if any; the key in 11 pt monospaced muted; the priority mark; a small `lock.fill` in orange when blocked
  - title in `.callout`, up to three lines
  - line 3 (caption): assignee name in muted; "claimed: NAME" capsule with `Palette.accent.opacity(0.16)` fill and accent text; label capsules with `Color.white.opacity(0.06)` fill
- Banners (needs login, offline): caption text in orange on `Color.orange.opacity(0.08)`, corner radius 8, padding 12 (as mb-env does).

## Type and spacing rules

System font throughout; monospaced only for issue keys and cursors. No custom fonts, no gradients, no shadows. Every bordered thing uses the same 1 pt `Palette.line`. Corner radii: 8 rows, 9 cards, 10 panels.
