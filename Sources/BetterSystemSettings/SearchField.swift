import AppKit
import SwiftUI

// Native search field; SwiftUI focus doesn't reach toolbar text fields.
struct SearchField: NSViewRepresentable {
    @Binding var text: String
    let onSubmit: () -> Void
    // Tab and Down pass 1, Shift-Tab and Up pass -1.
    let onMove: (Int) -> Void
    // Called when Escape is pressed with nothing typed.
    let onEscape: () -> Void

    private static weak var current: NSSearchField?

    static func focus() {
        current?.window?.makeFirstResponder(current)
    }

    func makeCoordinator() -> Coordinator { Coordinator(self) }

    func makeNSView(context: Context) -> NSSearchField {
        let field = NSSearchField()
        field.placeholderString = tr("Search")
        field.delegate = context.coordinator
        Self.current = field
        return field
    }

    func updateNSView(_ field: NSSearchField, context: Context) {
        context.coordinator.parent = self
        if field.stringValue != text { field.stringValue = text }
    }

    final class Coordinator: NSObject, NSSearchFieldDelegate {
        var parent: SearchField

        init(_ parent: SearchField) { self.parent = parent }

        func controlTextDidChange(_ notification: Notification) {
            guard let field = notification.object as? NSSearchField else { return }
            parent.text = field.stringValue
        }

        func control(_ control: NSControl, textView: NSTextView, doCommandBy selector: Selector) -> Bool {
            if selector == #selector(NSResponder.insertNewline(_:)) {
                parent.onSubmit()
                return true
            }
            // With nothing typed, Tab moves on to the pane's controls as usual.
            let searching = !control.stringValue.isEmpty
            if searching, selector == #selector(NSResponder.insertTab(_:)) || selector == #selector(NSResponder.moveDown(_:)) {
                parent.onMove(1)
                return true
            }
            if searching, selector == #selector(NSResponder.insertBacktab(_:)) || selector == #selector(NSResponder.moveUp(_:)) {
                parent.onMove(-1)
                return true
            }
            if selector == #selector(NSResponder.cancelOperation(_:)), control.stringValue.isEmpty {
                parent.onEscape()
                return true
            }
            return false
        }
    }
}
