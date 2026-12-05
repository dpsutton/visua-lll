import SwiftUI

/// Dark-only Workbench palette, copied character for character from docs/DESIGN.md.
enum Palette {
    static let canvas  = Color(red: 0.075, green: 0.086, blue: 0.105)   // main background
    static let sidebar = Color(red: 0.060, green: 0.069, blue: 0.085)   // sidebar background
    static let panel   = Color(red: 0.105, green: 0.120, blue: 0.143)   // cards, selected row, panels
    static let line    = Color.white.opacity(0.08)                      // 1 pt borders and dividers
    static let accent  = Color(red: 0.47, green: 0.84, blue: 0.73)      // mint: live dot, selection, badges
    static let muted   = Color(red: 0.55, green: 0.60, blue: 0.66)      // secondary text
    static let text    = Color.white.opacity(0.92)
}
