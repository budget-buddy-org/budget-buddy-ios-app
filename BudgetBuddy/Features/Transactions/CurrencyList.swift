import SwiftUI

struct Currency: Identifiable, Hashable {
    var id: String { code }
    let code: String
    let symbol: String
    let localizedName: String
}

extension Currency {
    // Computed once on first access (~170 items)
    static let allCurrencies: [Currency] = Locale.commonISOCurrencyCodes.compactMap { code in
        let locale = Locale(identifier: Locale.identifier(fromComponents: [NSLocale.Key.currencyCode.rawValue: code]))
        guard let symbol = locale.currencySymbol,
              let name = locale.localizedString(forCurrencyCode: code)
        else { return nil }
        return Currency(code: code, symbol: symbol, localizedName: name)
    }.sorted { $0.localizedName < $1.localizedName }

    static func find(code: String) -> Currency? {
        allCurrencies.first { $0.code == code }
    }
}

struct CurrencyList: View {
    @Environment(\.dismiss) private var dismiss

    let preselectedCurrency: Currency?
    let onSelection: (Currency) -> Void

    @State private var searchText = ""

    private var filteredCurrencies: [Currency] {
        guard !searchText.isEmpty else { return Currency.allCurrencies }
        let query = searchText.lowercased()
        return Currency.allCurrencies.filter {
            $0.localizedName.lowercased().contains(query)
                || $0.code.lowercased().contains(query)
                || $0.symbol.lowercased().contains(query)
        }
    }

    var body: some View {
        NavigationStack {
            List(filteredCurrencies) { currency in
                Button {
                    onSelection(currency)
                    dismiss()
                } label: {
                    HStack {
                        VStack(alignment: .leading, spacing: 2) {
                            Text(currency.localizedName)
                                .foregroundStyle(.primary)
                            Text("\(currency.code) · \(currency.symbol)")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                        Spacer()
                        if preselectedCurrency == currency {
                            Image(systemName: "checkmark")
                                .bold()
                                .foregroundStyle(.tint)
                        }
                    }
                    .contentShape(.rect)
                }
                .buttonStyle(.plain)
            }
            .searchable(text: $searchText, prompt: "Search currencies")
            .navigationTitle("Currency")
#if os(iOS)
            .navigationBarTitleDisplayMode(.inline)
#endif
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel", action: dismiss.callAsFunction)
                }
            }
        }
    }
}

#Preview {
    CurrencyList(preselectedCurrency: Currency.find(code: "USD")) { _ in }
}
