import AppKit

/// The sheet behind the "Options…" button of System Settings.
final class OptionsSheet: NSObject {
    private let onSave: (Settings) -> Void
    private let facePopup = NSPopUpButton()
    private let secondsCheckbox = NSButton(checkboxWithTitle: OptionsSheet.text("seconds"), target: nil, action: nil)

    private(set) lazy var window: NSWindow = makeWindow()

    init(onSave: @escaping (Settings) -> Void) {
        self.onSave = onSave
        super.init()
        facePopup.addItems(withTitles: Settings.Face.allCases.map(\.name))
    }

    func show(_ settings: Settings) {
        facePopup.selectItem(at: settings.face.rawValue)
        secondsCheckbox.state = settings.showSeconds ? .on : .off
    }

    private func makeWindow() -> NSWindow {
        let cancel = NSButton(title: Self.text("cancel"), target: self, action: #selector(close))
        cancel.keyEquivalent = "\u{1b}"
        let ok = NSButton(title: Self.text("ok"), target: self, action: #selector(save))
        ok.keyEquivalent = "\r"

        let faceRow = NSStackView(views: [NSTextField(labelWithString: Self.text("typeface")), facePopup])
        let stack = NSStackView(views: [faceRow, secondsCheckbox, NSStackView(views: [cancel, ok])])
        stack.orientation = .vertical
        stack.alignment = .leading
        stack.spacing = 16
        stack.edgeInsets = NSEdgeInsets(top: 20, left: 20, bottom: 20, right: 20)

        let window = NSWindow(contentRect: NSRect(origin: .zero, size: stack.fittingSize),
                              styleMask: .titled, backing: .buffered, defer: true)
        window.isReleasedWhenClosed = false
        window.contentView = stack
        return window
    }

    @objc private func save() {
        onSave(Settings(face: Settings.Face(rawValue: facePopup.indexOfSelectedItem) ?? .helvetica,
                        showSeconds: secondsCheckbox.state == .on))
        close()
    }

    @objc private func close() {
        if let parent = window.sheetParent { parent.endSheet(window) } else { window.close() }
    }

    private static func text(_ key: String) -> String {
        Bundle(for: OptionsSheet.self).localizedString(forKey: key, value: nil, table: nil)
    }
}
