import SwiftUI

// MARK: - Edit Dashboard sheet

struct ChartsDashboardEditView: View {
    @Environment(\.dismiss) private var dismiss
    let store: ChartLayoutStore
    let model: ChartsFeatureModel

    @State private var resizeTarget: ChartType?
    @State private var showAddChart = false

    private var hiddenCards: [ChartCardConfig] {
        store.cards.filter { !$0.isVisible }
    }

    var body: some View {
        NavigationStack {
            List {
                Section {
                    Text("Drag to reorder, resize, or hide charts.")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                }

                Section("Visible Charts") {
                    ForEach(store.visibleCards, id: \.typeRaw) { config in
                        ChartEditRow(config: config, store: store) {
                            resizeTarget = config.type
                        }
                    }
                    .onMove { store.move(from: $0, to: $1) }
                }

                if !hiddenCards.isEmpty {
                    Section("Hidden Charts") {
                        ForEach(hiddenCards, id: \.typeRaw) { config in
                            ChartEditRow(config: config, store: store) {
                                resizeTarget = config.type
                            }
                        }
                    }
                }

                Section {
                    Button {
                        showAddChart = true
                    } label: {
                        Label("Add Chart", systemImage: "plus")
                    }
                }
            }
            .environment(\.editMode, .constant(.active))
            .navigationTitle("Edit Dashboard")
#if os(iOS)
            .navigationBarTitleDisplayMode(.inline)
#endif
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") { dismiss() }
                        .fontWeight(.semibold)
                }
            }
            .sensoryFeedback(.impact(flexibility: .rigid), trigger: store.cards.map(\.sortOrder))
        }
        .sheet(item: $resizeTarget) { type in
            ChartResizeSheet(type: type, store: store)
        }
        .sheet(isPresented: $showAddChart) {
            AddChartCatalogView(store: store, model: model)
        }
    }
}

// MARK: - Chart edit row

struct ChartEditRow: View {
    let config: ChartCardConfig
    let store: ChartLayoutStore
    let onResize: () -> Void

    var body: some View {
        HStack(spacing: 12) {
            Image(systemName: config.type.systemImage)
                .foregroundStyle(.tint)
                .frame(width: 28)

            Text(config.type.title)

            Spacer()

            Button(action: onResize) {
                HStack(spacing: 3) {
                    Text(config.size.label)
                        .font(.caption)
                    Image(systemName: "chevron.down")
                        .font(.caption2)
                }
                .foregroundStyle(.secondary)
                .padding(.horizontal, 8)
                .padding(.vertical, 4)
                .background(.quaternary, in: Capsule())
            }
            .buttonStyle(.plain)

            Button {
                store.toggleVisibility(for: config.type)
            } label: {
                Image(systemName: config.isVisible ? "eye" : "eye.slash")
                    .foregroundStyle(.secondary)
            }
            .buttonStyle(.plain)
            .accessibilityLabel(config.isVisible ? "Hide \(config.type.title)" : "Show \(config.type.title)")
            .sensoryFeedback(.selection, trigger: config.isVisible)
        }
    }
}

// MARK: - Resize sheet

struct ChartResizeSheet: View {
    @Environment(\.dismiss) private var dismiss
    let type: ChartType
    let store: ChartLayoutStore

    @State private var selectedSize: ChartSize

    init(type: ChartType, store: ChartLayoutStore) {
        self.type = type
        self.store = store
        _selectedSize = State(initialValue: store.config(for: type)?.size ?? .medium)
    }

    var body: some View {
        NavigationStack {
            List {
                Section {
                    Text("Select a size for \"\(type.title)\"")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                }

                ForEach(ChartSize.allCases) { size in
                    Button {
                        selectedSize = size
                    } label: {
                        HStack(spacing: 16) {
                            RoundedRectangle(cornerRadius: 6)
                                .fill(.quaternary)
                                .frame(width: 80, height: thumbnailHeight(size))
                                .accessibilityHidden(true)

                            VStack(alignment: .leading, spacing: 2) {
                                Text(size.label)
                                    .font(.body.weight(.medium))
                                Text("\(Int(size.height)) pt")
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                            }

                            Spacer()

                            Image(systemName: selectedSize == size ? "checkmark.circle.fill" : "circle")
                                .foregroundStyle(selectedSize == size ? Color.accentColor : Color.secondary)
                                .font(.title2)
                        }
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("\(size.label), \(Int(size.height)) pt\(selectedSize == size ? ", selected" : "")")
                    .sensoryFeedback(.selection, trigger: selectedSize)
                }
            }
            .navigationTitle("Chart Size")
#if os(iOS)
            .navigationBarTitleDisplayMode(.inline)
#endif
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Apply") {
                        store.setSize(selectedSize, for: type)
                        dismiss()
                    }
                }
            }
        }
        .presentationDetents([.medium])
    }

    private func thumbnailHeight(_ size: ChartSize) -> CGFloat {
        switch size {
        case .small:  36
        case .medium: 52
        case .large:  72
        }
    }
}

// MARK: - Add chart catalog

struct AddChartCatalogView: View {
    @Environment(\.dismiss) private var dismiss
    let store: ChartLayoutStore
    let model: ChartsFeatureModel

    @State private var query = ""

    private var filtered: [ChartType] {
        query.isEmpty
            ? ChartType.allCases
            : ChartType.allCases.filter { $0.title.localizedCaseInsensitiveContains(query) }
    }

    var body: some View {
        NavigationStack {
            List(filtered) { type in
                let isVisible = store.config(for: type)?.isVisible == true
                HStack(spacing: 12) {
                    chartPreview(for: type)
                        .clipShape(RoundedRectangle(cornerRadius: 8))

                    VStack(alignment: .leading, spacing: 2) {
                        Text(type.title)
                            .font(.body.weight(.medium))
                        Text(type.description)
                            .font(.caption)
                            .foregroundStyle(.secondary)
                            .lineLimit(2)
                    }

                    Spacer()

                    Button {
                        if !isVisible { store.toggleVisibility(for: type) }
                    } label: {
                        Image(systemName: isVisible ? "checkmark.circle.fill" : "plus.circle.fill")
                            .foregroundStyle(isVisible ? Color.green : Color.accentColor)
                            .font(.title2)
                    }
                    .buttonStyle(.plain)
                    .disabled(isVisible)
                    .accessibilityLabel(isVisible ? "\(type.title) already added" : "Add \(type.title)")
                }
            }
            .searchable(text: $query, prompt: "Search charts")
            .navigationTitle("Add Chart")
#if os(iOS)
            .navigationBarTitleDisplayMode(.inline)
#endif
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") { dismiss() }
                }
            }
        }
    }

    @ViewBuilder
    private func chartPreview(for type: ChartType) -> some View {
        chartContent(for: type, model: model)
            .frame(width: 200, height: 120)
            .scaleEffect(0.4, anchor: .topLeading)
            .frame(width: 80, height: 48)
            .clipped()
            .allowsHitTesting(false)
            .accessibilityHidden(true)
    }
}
