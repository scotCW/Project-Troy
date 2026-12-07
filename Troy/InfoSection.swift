import SwiftUI

/// A titled block of text. Each one takes focus, so the remote can scroll the page and VoiceOver reads it a section at a time.
struct InfoSection: View {
    let title: String
    let text: String
    @FocusState private var focused: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text(title).font(.title3.bold())
            Text(text).font(.body)
        }
        .padding(24)
        .background(Color.primary.opacity(focused ? 0.12 : 0), in: .rect(cornerRadius: 16))
        .focusable()
        .focused($focused)
        .accessibilityElement(children: .combine)
    }
}
