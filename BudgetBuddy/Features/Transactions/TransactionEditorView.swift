import BudgetBuddyContracts
import BudgetBuddyShared
import BudgetBuddySharedUI
import SwiftUI

struct TransactionEditorView: View {
    let model: TransactionsFeatureModel
    @Environment(\.dismiss) private var dismiss

    private enum CategorySelection: Hashable {
        case none
        case category(UUID)
        case createNew
    }

#if os(iOS)
    /// Which input surface is active. The amount uses the in-app calculator keypad; the note uses
    /// the system keyboard. Only one is shown at a time so they never fight for the bottom inset.
    private enum ActiveInput {
        case amount
        case note
    }

    @State private var expression = MoneyExpression()
    @State private var activeInput: ActiveInput = .amount
    @State private var showDatePicker = false
    /// System keyboard height, learned once the note's keyboard appears, used to size the keypad to
    /// match. `nil` until then — the keypad uses its intrinsic height as a fallback.
    @State private var keypadHeight: CGFloat?
    @FocusState private var isNoteFocused: Bool
#else
    @State private var amountText = ""
    /// Large amount-field size on macOS/visionOS, scaled with Dynamic Type.
    @ScaledMetric(relativeTo: .largeTitle) private var legacyAmountFontSize: CGFloat = 48
#endif
    @State private var showCurrencyPicker = false
    @State private var showCategoryCreation = false
    @State private var isCreatingCategory = false
    @State private var categoryIdBeforeCreation: UUID? = nil

    var body: some View {
        NavigationStack {
            editorContent
                .navigationTitle(title)
#if os(iOS)
                .navigationBarTitleDisplayMode(.inline)
#endif
                .toolbar { toolbarContent }
                .overlay {
                    if model.isSaving { ProgressView() }
                }
                .sheet(isPresented: $showCurrencyPicker) {
                    CurrencyList(
                        preselectedCurrency: Currency.find(code: model.editorDraft.currency),
                        onSelection: { model.editorDraft.currency = $0.code }
                    )
                }
#if os(iOS)
                .sheet(isPresented: $showDatePicker) {
                    DatePickerSheet(date: dateBinding)
                }
#endif
                .sheet(isPresented: $showCategoryCreation, onDismiss: {
                    if model.editorDraft.categoryId != categoryIdBeforeCreation {
                        isCreatingCategory = false
                    }
                }) {
                    NewCategorySheet(model: model)
                }
                .onAppear(perform: setup)
                // A failed save is a discrete action — report it via an alert over the editor
                // rather than a footnote the user might tap past.
                .errorAlert(message: editorErrorBinding)
#if os(iOS)
                .onChange(of: expression) {
                    model.editorDraft.amountMinorUnits = expression.minorUnits
                }
                .onChange(of: isNoteFocused) { _, focused in
                    // Surrender the keypad to the system keyboard while editing the note.
                    if focused { activeInput = .note }
                }
                .onChange(of: model.editorDraft.currency) { _, newCurrency in
                    // Rebuild the expression for the new currency's decimal scale, preserving
                    // the displayed major-unit value (e.g. "500" stays "500" in JPY or KWD).
                    expression = expression.converting(
                        to: CurrencyFractionDigits.digits(for: newCurrency)
                    )
                }
#endif
        }
    }

    private var editorErrorBinding: Binding<String?> {
        Binding(
            get: { model.editorErrorMessage },
            set: { if $0 == nil { model.dismissEditorError() } }
        )
    }

    // MARK: - Content

    @ViewBuilder
    private var editorContent: some View {
#if os(iOS)
        iosContent
#else
        legacyForm
#endif
    }

    @ToolbarContentBuilder
    private var toolbarContent: some ToolbarContent {
        cancelToolbarItem {
            model.dismissSheet()
            dismiss()
        }
#if !os(iOS)
        // On iOS the Save action lives in the bottom action bar (Revolut-style pill).
        ToolbarItem(placement: .confirmationAction) {
            Button(saveButtonTitle) { save() }
                .buttonStyle(.borderedProminent)
                .disabled(!canSave)
                .accessibilityIdentifier(AID.TransactionEditor.saveButton)
        }
#endif
    }

#if os(iOS)
    // MARK: - iOS layout (Revolut-style, single screen, no scrolling)

    private var iosContent: some View {
        @Bindable var model = model
        return VStack(spacing: 0) {
            Picker("Type", selection: $model.editorDraft.type) {
                ForEach(TransactionType.allCases, id: \.self) { type in
                    Text(type.rawValue.capitalized).tag(type)
                }
            }
            .pickerStyle(.segmented)
            .padding(.horizontal)
            .padding(.top, 8)
            .accessibilityIdentifier(AID.TransactionEditor.typePicker)

            Spacer(minLength: 12)

            VStack(spacing: 16) {
                amountHeader
                chipsRow
                if let amountValidationMessage {
                    Label(amountValidationMessage, systemImage: "exclamationmark.triangle")
                        .font(.footnote)
                        .foregroundStyle(.orange)
                }
            }
            .padding(.horizontal)

            Spacer(minLength: 12)

            // Save failures surface as an alert (see `.errorAlert`); only the degraded
            // category-load notice stays inline here.
            if let message = model.categoriesErrorMessage {
                Label(message, systemImage: "exclamationmark.triangle")
                    .font(.footnote)
                    .foregroundStyle(.orange)
                    .padding(.horizontal)
                    .padding(.bottom, 4)
            }

            noteField
                .padding(.horizontal)
                .padding(.bottom, 8)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .trackingKeyboardHeight($keypadHeight)
        .safeAreaInset(edge: .bottom, spacing: 0) {
            VStack(spacing: 0) {
                bottomActionBar
                if activeInput == .amount {
                    CalculatorKeypad(expression: $expression)
                        .frame(height: keypadHeight ?? Self.fallbackKeypadHeight)
                        .transition(.move(edge: .bottom))
                }
            }
            .background(Color(.systemGroupedBackground))
            .animation(.snappy(duration: 0.25), value: activeInput)
        }
        // Paint the grouped background behind *everything*, ignoring the keyboard safe area, so the
        // system keyboard's rounded top corners reveal the same grey rather than the sheet's white
        // base colour.
        .background(Color(.systemGroupedBackground).ignoresSafeArea())
    }

    /// The big Revolut-style amount display. Tapping it makes the calculator keypad the active
    /// input (dismissing the note's system keyboard).
    private var amountHeader: some View {
        Button {
            isNoteFocused = false
            activeInput = .amount
        } label: {
            AmountHeaderView(
                expression: expression,
                currencySymbol: currencySymbol,
                amountColor: AmountStyle.color(for: model.editorDraft.type)
            )
            .padding(.vertical, 4)
        }
        .buttonStyle(.plain)
    }

    /// Category + currency selectors rendered as Revolut-style pill chips below the amount.
    private var chipsRow: some View {
        HStack(spacing: 8) {
            Spacer(minLength: 0)
            categoryChip
            currencyChip
            Spacer(minLength: 0)
        }
    }

    private var categoryChip: some View {
        Menu {
            Button("None") { model.editorDraft.categoryId = nil }
            ForEach(model.categories) { category in
                Button(category.name) { model.editorDraft.categoryId = category.id }
            }
            Divider()
            Button("Create Category", systemImage: "plus") {
                categoryIdBeforeCreation = model.editorDraft.categoryId
                showCategoryCreation = true
            }
        } label: {
            chipLabel(
                text: selectedCategoryName ?? "Category",
                isPlaceholder: selectedCategoryName == nil
            )
        }
        .tint(.primary)
        .accessibilityIdentifier(AID.TransactionEditor.categoryPicker)
    }

    private var currencyChip: some View {
        Button {
            showCurrencyPicker = true
        } label: {
            chipLabel(text: model.editorDraft.currency, isPlaceholder: false)
        }
        .buttonStyle(.plain)
    }

    private func chipLabel(text: String, isPlaceholder: Bool) -> some View {
        HStack(spacing: 6) {
            Text(text)
                .font(.subheadline.weight(.semibold))
            Image(systemName: "chevron.down")
                .font(.caption2.weight(.bold))
        }
        .foregroundStyle(isPlaceholder ? AnyShapeStyle(.secondary) : AnyShapeStyle(.primary))
        .padding(.horizontal, 14)
        .padding(.vertical, 8)
        .background(Color(.tertiarySystemFill), in: .capsule)
    }

    private var selectedCategoryName: String? {
        guard let id = model.editorDraft.categoryId else { return nil }
        return model.categories.first { $0.id == id }?.name
    }

    /// A compact, native-styled note field that sits just above the action bar. A trailing clear
    /// button mirrors the system search field: it appears only when there's text and wipes it on
    /// tap, keeping the keyboard up.
    private var noteField: some View {
        @Bindable var model = model
        let hasText = !model.editorDraft.description.isEmpty
        return TextField("Add a note", text: $model.editorDraft.description, axis: .vertical)
            .lineLimit(1...3)
            .focused($isNoteFocused)
            .textInputAutocapitalization(.sentences)
            .autocorrectionDisabled(false)
            // Reserve space for the clear button so the text never reflows under it (the button
            // lives in an overlay and so doesn't participate in layout itself).
            .padding(.trailing, hasText ? 28 : 0)
            .overlay(alignment: .trailing) {
                if hasText {
                    Button {
                        model.editorDraft.description = ""
                        isNoteFocused = true
                    } label: {
                        Image(systemName: "xmark.circle.fill")
                            .font(.body)
                            .foregroundStyle(.tertiary)
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("Clear note")
                    .transition(.opacity)
                }
            }
            .animation(.easeInOut(duration: 0.15), value: hasText)
            .padding(.horizontal, 16)
            .padding(.vertical, 16)
            .background(Color(.secondarySystemGroupedBackground), in: .rect(cornerRadius: 18))
    }

    /// Revolut-style bottom bar: a circular date button beside a full-width Save pill, sitting
    /// above the calculator keypad. Both are flat (no shadow) to match the chips and note field.
    private var bottomActionBar: some View {
        HStack(spacing: 12) {
            dateButton
            savePill
        }
        .padding(.horizontal, 16)
        .padding(.top, 10)
        .padding(.bottom, 8)
    }

    private var dateButton: some View {
        Button {
            isNoteFocused = false
            showDatePicker = true
        } label: {
            Image(systemName: "calendar")
                .font(.title2.weight(.medium))
                .frame(width: Self.actionHeight, height: Self.actionHeight)
        }
        .buttonStyle(ActionCircleButtonStyle())
        .accessibilityLabel("Date")
        .accessibilityValue(model.editorDraft.date.formatted(date: .abbreviated, time: .omitted))
    }

    private var savePill: some View {
        Button {
            save()
        } label: {
            Text(saveButtonTitle)
                .font(.headline)
                .frame(maxWidth: .infinity)
                .frame(height: Self.actionHeight)
        }
        .buttonStyle(ActionPillButtonStyle(isEnabled: canSave))
        .disabled(!canSave)
        .accessibilityIdentifier(AID.TransactionEditor.saveButton)
    }

    /// Shared height for the date button and Save pill (matched to the Revolut layout).
    private static let actionHeight: CGFloat = 60

    /// Keypad height used until the system keyboard has appeared once and its real height is known.
    /// Sized to a typical portrait keyboard so the keys never stretch into the empty sheet, and so
    /// the first render already lines up closely with the keyboard it will be measured against.
    private static let fallbackKeypadHeight: CGFloat = 300

    private var currencySymbol: String {
        Currency.find(code: model.editorDraft.currency)?.symbol ?? model.editorDraft.currency
    }

    private var dateBinding: Binding<Date> {
        @Bindable var model = model
        return $model.editorDraft.date
    }
#endif

#if !os(iOS)
    // MARK: - macOS / visionOS layout (grouped form with system keyboard)

    private var legacyForm: some View {
        @Bindable var model = model
        return Form {
            Section {
                Picker("Type", selection: $model.editorDraft.type) {
                    ForEach(TransactionType.allCases, id: \.self) { type in
                        Text(type.rawValue.capitalized).tag(type)
                    }
                }
                .pickerStyle(.segmented)
                .accessibilityIdentifier(AID.TransactionEditor.typePicker)
            }

            Section {
                legacyAmountField
                    .listRowSeparator(.hidden)
                currencyButton
                    .listRowSeparator(.hidden)
                if let amountValidationMessage {
                    Label(amountValidationMessage, systemImage: "exclamationmark.triangle")
                        .font(.footnote)
                        .foregroundStyle(.orange)
                        .listRowSeparator(.hidden)
                }
            }

            Section("Details") {
                categoryFormPicker
                datePicker
            }

            Section("Note") {
                TextField("Optional description", text: $model.editorDraft.description, axis: .vertical)
                    .lineLimit(3...6)
                    .autocorrectionDisabled(false)
            }

            if let message = model.categoriesErrorMessage {
                Section {
                    Label(message, systemImage: "exclamationmark.triangle")
                        .foregroundStyle(.orange)
                }
            }
            // Save failures surface as an alert (see `.errorAlert`), not an inline section.
        }
#if os(macOS)
        .formStyle(.grouped)
#endif
    }

    private var legacyAmountField: some View {
        @Bindable var model = model
        return TextField("", text: $amountText)
            .font(.system(size: legacyAmountFontSize, weight: .bold, design: .rounded))
            .multilineTextAlignment(.center)
            .lineLimit(1)
            .minimumScaleFactor(0.5)
            .frame(maxWidth: .infinity, minHeight: 72)
            .overlay {
                if amountText.isEmpty {
                    Text("0")
                        .font(.system(size: legacyAmountFontSize, weight: .bold, design: .rounded))
                        .foregroundStyle(.tertiary)
                        .allowsHitTesting(false)
                }
            }
            .accessibilityLabel("Amount")
            .accessibilityIdentifier(AID.TransactionEditor.amountField)
            .onChange(of: amountText) { _, newValue in
                model.editorDraft.amountMinorUnits = TransactionAmountFormatter.parseMinorUnits(
                    newValue,
                    currencyCode: model.editorDraft.currency
                )
            }
    }

    private var currencyButton: some View {
        HStack {
            Spacer()
            Button {
                showCurrencyPicker = true
            } label: {
                HStack(spacing: 4) {
                    Text(model.editorDraft.currency)
                        .font(.subheadline.weight(.semibold))
                    Image(systemName: "chevron.down")
                        .font(.caption.weight(.semibold))
                }
            }
            .buttonStyle(.bordered)
            Spacer()
        }
        .padding(.bottom, 8)
    }

    @ViewBuilder
    private var categoryFormPicker: some View {
        Picker("Category", selection: categoryPickerBinding) {
            Text("None").tag(CategorySelection.none)
            ForEach(model.categories) { category in
                Text(category.name).tag(CategorySelection.category(category.id))
            }
            Text("Create Category").tag(CategorySelection.createNew)
        }
        .accessibilityIdentifier(AID.TransactionEditor.categoryPicker)

        if isCreatingCategory {
            Button("Add Category") {
                categoryIdBeforeCreation = model.editorDraft.categoryId
                showCategoryCreation = true
            }
        }
    }

    private var datePicker: some View {
        @Bindable var model = model
        return DatePicker("Date", selection: $model.editorDraft.date, displayedComponents: .date)
    }

    private var categoryPickerBinding: Binding<CategorySelection> {
        Binding(
            get: {
                if isCreatingCategory { return .createNew }
                guard let id = model.editorDraft.categoryId else { return .none }
                return .category(id)
            },
            set: { selection in
                switch selection {
                case .none:
                    model.editorDraft.categoryId = nil
                    isCreatingCategory = false
                case .category(let id):
                    model.editorDraft.categoryId = id
                    isCreatingCategory = false
                case .createNew:
                    isCreatingCategory = true
                }
            }
        )
    }
#endif

    // MARK: - Save

    private var canSave: Bool {
        !model.isSaving && model.canSaveTransaction && model.hasEditorChanges
    }

    private func save() {
        Task {
            await model.saveEditor()
            if model.presentedSheet == nil {
                dismiss()
            }
        }
    }

    private func setup() {
        if model.editorDraft.currency.isEmpty {
            model.editorDraft.currency = "USD"
        }
#if os(iOS)
        expression = MoneyExpression(
            minorUnits: model.editorDraft.amountMinorUnits,
            fractionDigits: CurrencyFractionDigits.digits(for: model.editorDraft.currency)
        )
        activeInput = .amount
#else
        amountText = TransactionAmountFormatter.editableString(
            fromMinorUnits: model.editorDraft.amountMinorUnits,
            currencyCode: model.editorDraft.currency
        )
#endif
    }

    // MARK: - Validation

    /// Inline amount error, surfaced only once the user has entered something so the
    /// field doesn't nag while empty. `nil` parse means out-of-range / non-numeric.
    private var amountValidationMessage: String? {
#if os(iOS)
        guard !expression.isEmpty else { return nil }
#else
        guard !amountText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else { return nil }
#endif
        guard let amount = model.editorDraft.amountMinorUnits else {
            return "Enter a valid amount."
        }
        return SchemaValidation.error(
            for: amount,
            against: TransactionWrite.amountRule,
            label: "Amount",
            format: { TransactionAmountFormatter.decimalString(fromMinorUnits: $0, currencyCode: model.editorDraft.currency) }
        )
    }

    // MARK: - Helpers

    private var title: String {
        switch model.editorMode {
        case .create: "Add Transaction"
        case .edit: "Edit Transaction"
        }
    }

    private var saveButtonTitle: String {
        switch model.editorMode {
        case .create: "Create"
        case .edit: "Save"
        }
    }
}

#if os(iOS)
// MARK: - Action button styles

/// Flat circular action button (the date button) — neutral fill, no shadow, so it reads the same
/// as the chips and note field.
private struct ActionCircleButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .foregroundStyle(.primary)
            .background(Color(.tertiarySystemFill), in: .circle)
            .contentShape(.circle)
            .opacity(configuration.isPressed ? 0.7 : 1)
            .animation(.easeOut(duration: 0.1), value: configuration.isPressed)
    }
}

/// Flat full-width prominent pill (the Save button) — accent fill when enabled, neutral fill when
/// disabled, no shadow in either state (matching Revolut's flat Continue button).
private struct ActionPillButtonStyle: ButtonStyle {
    let isEnabled: Bool

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .foregroundStyle(isEnabled ? AnyShapeStyle(Color.white) : AnyShapeStyle(.secondary))
            .background(
                isEnabled ? AnyShapeStyle(Color.accentColor) : AnyShapeStyle(Color(.tertiarySystemFill)),
                in: .capsule
            )
            .contentShape(.capsule)
            .opacity(configuration.isPressed ? 0.85 : 1)
            .animation(.easeOut(duration: 0.1), value: configuration.isPressed)
    }
}

// MARK: - Date Picker Sheet

/// A compact sheet hosting a graphical date picker, presented from the bottom action bar's
/// circular calendar button (Revolut-style).
private struct DatePickerSheet: View {
    @Binding var date: Date
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            DatePicker("Date", selection: $date, displayedComponents: .date)
                .datePickerStyle(.graphical)
                .labelsHidden()
                .padding()
                .frame(maxHeight: .infinity, alignment: .top)
                .navigationTitle("Date")
                .navigationBarTitleDisplayMode(.inline)
                .toolbar {
                    ToolbarItem(placement: .confirmationAction) {
                        Button("Done") { dismiss() }
                    }
                }
        }
        .presentationDetents([.medium])
        .presentationDragIndicator(.visible)
    }
}
#endif

// MARK: - New Category Sheet

private struct NewCategorySheet: View {
    let model: TransactionsFeatureModel
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        @Bindable var model = model
        return NavigationStack {
            Form {
                Section {
                    TextField("Name", text: $model.newCategoryName)
#if os(iOS)
                    .textInputAutocapitalization(.words)
#endif
                }

                if let error = model.categoryCreationErrorMessage {
                    Section {
                        Label(error, systemImage: "exclamationmark.triangle")
                            .foregroundStyle(.orange)
                    }
                }
            }
            .navigationTitle("New Category")
#if os(iOS)
            .navigationBarTitleDisplayMode(.inline)
#elseif os(macOS)
            .formStyle(.grouped)
#endif
            .toolbar {
                cancelToolbarItem {
                    model.newCategoryName = ""
                    dismiss()
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Create") {
                        Task {
                            await model.createCategory()
                            if model.categoryCreationErrorMessage == nil {
                                dismiss()
                            }
                        }
                    }
                    .buttonStyle(.borderedProminent)
                    .disabled(
                        model.newCategoryName.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
                            || model.isSavingCategory
                    )
                }
            }
            .overlay {
                if model.isSavingCategory { ProgressView() }
            }
        }
    }
}

#Preview {
    TransactionEditorView(model: TransactionsFeatureModel(
        transactionsRepository: MockTransactionsRepository(),
        categoryStore: CategoryStore(repository: MockCategoriesRepository())
    ))
}
