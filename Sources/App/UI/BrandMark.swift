import AppKit
import SwiftUI

struct BrandMark: View {
    var size: CGFloat = 38

    var body: some View {
        Image(nsImage: NSApplication.shared.applicationIconImage)
            .resizable()
            .interpolation(.high)
            .scaledToFit()
        .frame(width: size, height: size)
        .accessibilityLabel("QuickShelf")
    }
}
