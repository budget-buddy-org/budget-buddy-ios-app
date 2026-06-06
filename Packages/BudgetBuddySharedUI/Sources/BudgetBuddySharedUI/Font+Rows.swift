import SwiftUI

/// Centralized typography for content list rows, shared across the Dashboard,
/// Transactions, and Categories screens so the same role reads identically
/// everywhere. This is the type-scale counterpart to `AmountStyle` (which owns
/// row colors): emphasis comes from color, not from ad-hoc font sizes.
///
/// All members are built from semantic text styles, so they scale with Dynamic
/// Type automatically.
///
/// - `rowTitle`: the primary leading label (transaction description, category
///   name, breakdown category).
/// - `rowSubtitle`: a secondary line beneath the title — pair with `.secondary`.
/// - `rowMetadata`: tertiary metadata such as a date — pair with `.tertiary`.
/// - `rowAmount`: a trailing monetary value; numerals are monospaced so amounts
///   align vertically across rows. Sign/emphasis is carried by `AmountStyle`,
///   never by size.
public extension Font {
    static let rowTitle = Font.body
    static let rowSubtitle = Font.footnote
    static let rowMetadata = Font.caption
    static let rowAmount = Font.body.monospacedDigit()
}
