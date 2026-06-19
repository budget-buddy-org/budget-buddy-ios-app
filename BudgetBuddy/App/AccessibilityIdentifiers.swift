import Foundation

enum AID {
    enum Dashboard {
        static let monthPickerButton = "dashboard.monthPickerButton"
        static let monthChip = "dashboard.monthChip"
        static let thisMonthButton = "dashboard.thisMonthButton"
        static let netTotalRow = "dashboard.netTotalRow"
        static let categoryBreakdownRow = "dashboard.categoryBreakdownRow"
        static let seeAllButton = "dashboard.seeAllButton"
    }

    enum Transactions {
        static let addButton = "transactions.addButton"
        static let filtersButton = "transactions.filtersButton"
        static let filterChip = "transactions.filterChip"
        static let clearFiltersButton = "transactions.clearFiltersButton"
        static let filtersResetButton = "transactions.filtersSheet.resetButton"
        static let filtersSheetEndDateToggle = "transactions.filtersSheet.endDate.toggle"
        static let transactionRow = "transactions.transactionRow"
        static let searchField = "transactions.searchField"
    }

    enum TransactionEditor {
        static let typePicker = "transactionEditor.typePicker"
        static let amountField = "transactionEditor.amountField"
        static let categoryPicker = "transactionEditor.categoryPicker"
        static let saveButton = "transactionEditor.saveButton"

        /// Identifier for a calculator-keypad digit key (0–9), e.g. `key("4")`.
        static func key(_ symbol: String) -> String { "transactionEditor.key.\(symbol)" }
        static let keyDecimal = "transactionEditor.key.decimal"
        static let keyBackspace = "transactionEditor.key.backspace"
        static let keyEquals = "transactionEditor.key.equals"
    }

    enum Categories {
        static let addButton = "categories.addButton"
        static let categoryRow = "categories.categoryRow"
    }

    enum CategoryEditor {
        static let nameField = "categoryEditor.nameField"
        static let budgetField = "categoryEditor.budgetField"
        static let saveButton = "categoryEditor.saveButton"
    }

    enum Charts {
        static let rangeMenuButton = "charts.rangeMenuButton"
        static let monthChip = "charts.monthChip"
        static let thisMonthButton = "charts.thisMonthButton"
    }

    enum Settings {
        static let profileButton = "settings.profileButton"
        static let themePicker = "settings.themePicker"
        static let signOutButton = "settings.signOutButton"
        static let exitDemoButton = "settings.exitDemoButton"
    }

    enum AppLock {
        static let appLockToggle = "appLock.appLockToggle"
        static let unlockButton = "appLock.unlockButton"
    }
}
