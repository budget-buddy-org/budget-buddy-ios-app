import Foundation

enum AID {
    enum Dashboard {
        static let monthPickerButton = "dashboard.monthPickerButton"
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
    }

    enum Settings {
        static let profileButton = "settings.profileButton"
        static let themePicker = "settings.themePicker"
        static let signOutButton = "settings.signOutButton"
        static let exitDemoButton = "settings.exitDemoButton"
    }

    enum AppLock {
        static let biometricButton = "appLock.biometricButton"
        static let usePINButton = "appLock.usePINButton"
        static let useBiometricButton = "appLock.useBiometricButton"
        static let pinDeleteButton = "appLock.pinDeleteButton"
        static let biometricToggle = "appLock.biometricToggle"
        static let pinToggle = "appLock.pinToggle"
        static let changePINButton = "appLock.changePINButton"

        static func pinDigitButton(_ digit: String) -> String { "appLock.pin.\(digit)" }
    }
}
