#if os(iOS)
import Combine
import SwiftUI

extension View {
    /// Tracks the system keyboard's height — measured from the bottom safe-area edge — so an in-app
    /// keypad can be sized to match it.
    ///
    /// The amount field uses the calculator keypad while the note uses the system keyboard. Sizing
    /// the keypad to the keyboard's height keeps the layout above steady when the user switches
    /// between the two, instead of the content jumping by the difference in their heights.
    ///
    /// Observes both `keyboardWillShow` and `keyboardWillChangeFrame` so the height stays current
    /// across device rotation, predictive-bar toggles, and iPad floating/docked changes — all of
    /// which alter the keyboard height without a fresh "will show".
    ///
    /// The reported height is `nil` until the system keyboard has appeared at least once; callers
    /// fall back to the keypad's intrinsic size in the meantime.
    func trackingKeyboardHeight(_ height: Binding<CGFloat?>) -> some View {
        let center = NotificationCenter.default
        let keyboardFrameChanges = center
            .publisher(for: UIResponder.keyboardWillShowNotification)
            .merge(with: center.publisher(for: UIResponder.keyboardWillChangeFrameNotification))
        return onReceive(keyboardFrameChanges) { notification in
            guard
                let frame = notification.userInfo?[UIResponder.keyboardFrameEndUserInfoKey] as? CGRect,
                let window = keyWindow()
            else { return }
            // Ignore frames where the keyboard is docked off-screen (e.g. mid-dismissal), which
            // would otherwise overwrite the height with a transient/partial value.
            guard frame.minY < window.bounds.height else { return }
            // The keyboard frame reaches the screen edge; the keypad sits above the home indicator
            // (the bottom safe-area inset re-adds that gap below it), so subtract it back out to get
            // the height the keypad itself should occupy.
            let matched = frame.height - window.safeAreaInsets.bottom
            if matched > 0 {
                height.wrappedValue = matched
            }
        }
    }
}

@MainActor
private func keyWindow() -> UIWindow? {
    UIApplication.shared.connectedScenes
        .compactMap { $0 as? UIWindowScene }
        .flatMap(\.windows)
        .first(where: \.isKeyWindow)
}
#endif
