import ScreenSaver

/// What the user chose in the options sheet.
struct Settings {
    enum Face: Int, CaseIterable {
        case helvetica, fraktur

        var name: String { self == .fraktur ? "DominiumFraktur" : "Helvetica Neue" }
    }

    var face: Face
    var showSeconds: Bool

    private static let defaults = ScreenSaverDefaults(forModuleWithName: "local.clockinium.saver")

    static func load() -> Settings {
        defaults?.register(defaults: ["fraktur": false, "seconds": true])
        defaults?.synchronize()
        return Settings(face: defaults?.bool(forKey: "fraktur") == true ? .fraktur : .helvetica,
                        showSeconds: defaults?.bool(forKey: "seconds") ?? true)
    }

    func save() {
        Self.defaults?.set(face == .fraktur, forKey: "fraktur")
        Self.defaults?.set(showSeconds, forKey: "seconds")
        Self.defaults?.synchronize()
    }
}
