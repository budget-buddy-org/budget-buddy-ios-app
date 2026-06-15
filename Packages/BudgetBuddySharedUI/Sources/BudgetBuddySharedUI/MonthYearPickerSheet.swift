import SwiftUI

/// A sheet that lets the user pick a specific month and year via two wheel pickers.
public struct MonthYearPickerSheet: View {
    @Binding public var selectedDate: Date
    @Environment(\.dismiss) private var dismiss

    @State private var pickerMonth: Int
    @State private var pickerYear: Int
    private let yearRange: [Int]

    public init(selectedDate: Binding<Date>) {
        _selectedDate = selectedDate
        let cal = Calendar.current
        let date = selectedDate.wrappedValue
        _pickerMonth = State(initialValue: cal.component(.month, from: date))
        _pickerYear  = State(initialValue: cal.component(.year,  from: date))
        let now = cal.component(.year, from: .now)
        yearRange = Array((now - 10)...(now + 1))
    }

    public var body: some View {
        NavigationStack {
            HStack(spacing: 0) {
                Picker("Month", selection: $pickerMonth) {
                    ForEach(1...12, id: \.self) { m in
                        Text(verbatim: Calendar.current.monthSymbols[m - 1]).tag(m)
                    }
                }
                .pickerStyle(.wheel)
                .frame(maxWidth: .infinity)

                Picker("Year", selection: $pickerYear) {
                    ForEach(yearRange, id: \.self) { y in
                        Text(verbatim: String(y)).tag(y)
                    }
                }
                .pickerStyle(.wheel)
                .frame(width: 100)
            }
            .navigationTitle("Select Month")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") {
                        commit()
                        dismiss()
                    }
                }
            }
        }
        .presentationDetents([.height(300), .large])
        .presentationDragIndicator(.visible)
    }

    private func commit() {
        var comps = DateComponents()
        comps.year  = pickerYear
        comps.month = pickerMonth
        comps.day   = 1
        if let date = Calendar.current.date(from: comps) {
            selectedDate = date
        }
    }
}
