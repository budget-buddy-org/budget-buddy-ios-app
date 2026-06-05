import BudgetBuddyContracts
import Foundation

extension StringRule {
    /// The contracts generator emits JS-style regex literals (e.g. `"/^[A-Z]{3}$/"`).
    /// `Validator` feeds the pattern straight to `NSRegularExpression`, which treats the
    /// surrounding slashes as literals and never matches — so strip the `/…/` delimiters.
    var withNormalizedPattern: StringRule {
        guard let pattern, pattern.count >= 2, pattern.hasPrefix("/"), pattern.hasSuffix("/") else {
            return self
        }
        var copy = self
        copy.pattern = String(pattern.dropFirst().dropLast())
        return copy
    }
}

/// User-input validation backed by the OpenAPI-generated rules in the contracts
/// package. The schema is the single source of truth for limits: the actual checks
/// run through the generated `Validator` and the model `*Rule` constants
/// (`TransactionWrite.amountRule`, `CategoryWrite.nameRule`, …). Only the
/// user-facing copy lives here, so limits never drift from the contract.
enum SchemaValidation {
    /// Returns a human-readable error for `value` against a string `rule`, or `nil` when valid.
    static func error(for value: String, against rule: StringRule, label: String) -> String? {
        do {
            _ = try Validator.validate(value, against: rule.withNormalizedPattern)
            return nil
        } catch {
            let kinds = error.kinds
            if kinds.contains(.maxLength), let max = rule.maxLength {
                return "\(label) must be \(max) characters or fewer."
            }
            if kinds.contains(.minLength), let min = rule.minLength {
                return min <= 1 ? "\(label) is required." : "\(label) must be at least \(min) characters."
            }
            if kinds.contains(.pattern) {
                return "\(label) is not in a valid format."
            }
            return "\(label) is invalid."
        }
    }

    /// Returns a human-readable error for `value` against an `Int64` `rule`, or `nil` when valid.
    /// `format` renders bound values for the message (e.g. minor units → `"0.01"`).
    static func error(
        for value: Int64,
        against rule: NumericRule<Int64>,
        label: String,
        format: (Int64) -> String = { String($0) }
    ) -> String? {
        do {
            _ = try Validator.validate(value, against: rule)
            return nil
        } catch {
            let kinds = error.kinds
            if kinds.contains(.minimum), let minimum = rule.minimum {
                return "\(label) must be at least \(format(minimum))."
            }
            if kinds.contains(.maximum), let maximum = rule.maximum {
                return "\(label) must be at most \(format(maximum))."
            }
            if kinds.contains(.multipleOf), let multiple = rule.multipleOf {
                return "\(label) must be a multiple of \(format(multiple))."
            }
            return "\(label) is invalid."
        }
    }
}
