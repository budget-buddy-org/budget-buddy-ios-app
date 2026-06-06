import SwiftUI

struct PINEntryView: View {
    static let pinLength = 4

    let onComplete: (String) -> Void
    /// Increment from the parent to shake the dots and clear entered digits
    /// (e.g. after a wrong PIN).
    var errorTrigger: Int = 0

    @State private var digits: [Int] = []
    @State private var shakeAmount: CGFloat = 0

    var body: some View {
        VStack(spacing: 40) {
            dotsRow
            padGrid
        }
        .onChange(of: errorTrigger) { _, _ in
            triggerErrorShake()
        }
    }

    private var dotsRow: some View {
        HStack(spacing: 20) {
            ForEach(0..<Self.pinLength, id: \.self) { i in
                Circle()
                    .fill(i < digits.count ? Color.primary : Color.clear)
                    .overlay(Circle().stroke(Color.primary, lineWidth: 1.5))
                    .frame(width: 14, height: 14)
            }
        }
        .modifier(ShakeEffect(offset: shakeAmount))
    }

    private var padGrid: some View {
        VStack(spacing: 12) {
            ForEach([[1, 2, 3], [4, 5, 6], [7, 8, 9]], id: \.self) { row in
                HStack(spacing: 20) {
                    ForEach(row, id: \.self) { digit in
                        PINPadButton(label: "\(digit)") { append(digit) }
                    }
                }
            }
            HStack(spacing: 20) {
                Color.clear.frame(width: 76, height: 76)
                PINPadButton(label: "0") { append(0) }
                Button {
                    guard !digits.isEmpty else { return }
                    digits.removeLast()
                } label: {
                    Image(systemName: "delete.backward")
                        .font(.title2)
                        .frame(width: 76, height: 76)
                        .contentShape(Rectangle())
                }
                .foregroundStyle(.primary)
                .accessibilityIdentifier(AID.AppLock.pinDeleteButton)
            }
        }
    }

    private func triggerErrorShake() {
        withAnimation(.interpolatingSpring(stiffness: 500, damping: 10)) {
            shakeAmount += 1
        }
        digits = []
    }

    private func append(_ digit: Int) {
        guard digits.count < Self.pinLength else { return }
        digits.append(digit)
        if digits.count == Self.pinLength {
            let pin = digits.map { String($0) }.joined()
            digits = []
            onComplete(pin)
        }
    }
}

private struct ShakeEffect: GeometryEffect {
    var offset: CGFloat
    var animatableData: CGFloat {
        get { offset }
        set { offset = newValue }
    }

    func effectValue(size _: CGSize) -> ProjectionTransform {
        let translation = 10 * sin(offset * .pi * 3)
        return ProjectionTransform(CGAffineTransform(translationX: translation, y: 0))
    }
}

private struct PINPadButton: View {
    let label: String
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Text(label)
                .font(.title)
                .fontWeight(.light)
                .frame(width: 76, height: 76)
                .background(Circle().fill(.regularMaterial))
                .contentShape(Circle())
        }
        .foregroundStyle(.primary)
        .accessibilityIdentifier(AID.AppLock.pinDigitButton(label))
    }
}

#Preview {
    PINEntryView { pin in
        print("Entered: \(pin)")
    }
    .padding()
}
