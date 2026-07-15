import AppKit

enum StatusBarLogo {
    static let image: NSImage = {
        let image = NSImage(size: NSSize(width: 18, height: 18), flipped: false) { _ in
            NSColor.black.setFill()

            // The rear page keeps the layered-paper silhouette visible at menu-bar size.
            NSBezierPath(
                roundedRect: NSRect(x: 1.25, y: 2.25, width: 7.25, height: 12.5),
                xRadius: 2,
                yRadius: 2
            ).fill()

            // Front page: the lower diagonal forms the same V-shaped shelf as the app icon.
            let page = NSBezierPath()
            page.move(to: NSPoint(x: 5.25, y: 16.25))
            page.line(to: NSPoint(x: 15.25, y: 16.25))
            page.curve(
                to: NSPoint(x: 16.5, y: 15),
                controlPoint1: NSPoint(x: 16.05, y: 16.25),
                controlPoint2: NSPoint(x: 16.5, y: 15.8)
            )
            page.line(to: NSPoint(x: 16.5, y: 5.25))
            page.curve(
                to: NSPoint(x: 13.6, y: 2),
                controlPoint1: NSPoint(x: 16.5, y: 4.5),
                controlPoint2: NSPoint(x: 14.25, y: 2)
            )
            page.line(to: NSPoint(x: 10.25, y: 2))
            page.line(to: NSPoint(x: 4, y: 8.4))
            page.line(to: NSPoint(x: 4, y: 15))
            page.curve(
                to: NSPoint(x: 5.25, y: 16.25),
                controlPoint1: NSPoint(x: 4, y: 15.8),
                controlPoint2: NSPoint(x: 4.45, y: 16.25)
            )
            page.close()

            // Keep the plus as negative space so the template remains legible in both themes.
            page.move(to: NSPoint(x: 11.65, y: 14.2))
            page.line(to: NSPoint(x: 13.05, y: 14.2))
            page.line(to: NSPoint(x: 13.05, y: 13.05))
            page.line(to: NSPoint(x: 14.2, y: 13.05))
            page.line(to: NSPoint(x: 14.2, y: 11.65))
            page.line(to: NSPoint(x: 13.05, y: 11.65))
            page.line(to: NSPoint(x: 13.05, y: 10.5))
            page.line(to: NSPoint(x: 11.65, y: 10.5))
            page.line(to: NSPoint(x: 11.65, y: 11.65))
            page.line(to: NSPoint(x: 10.5, y: 11.65))
            page.line(to: NSPoint(x: 10.5, y: 13.05))
            page.line(to: NSPoint(x: 11.65, y: 13.05))
            page.close()
            page.windingRule = .evenOdd
            page.fill()

            return true
        }
        image.isTemplate = true
        image.accessibilityDescription = "QuickShelf"
        return image
    }()
}
