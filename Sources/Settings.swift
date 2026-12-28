import ScreenSaver

/// What the user chose in the options sheet.
struct Settings {
    enum Face: Int, CaseIterable {
        case helvetica, fraktur

        var name: String { self == .fraktur ? "DominiumFraktur" : "Helvetica Neue" }
    }

    var face: Face

    private static let defaults = ScreenSaverDefaults(forModuleWithName: "local.clockinium.saver")

    static func load() -> Settings {
        defaults?.register(defaults: ["fraktur": false])
        defaults?.synchronize()
        return Settings(face: defaults?.bool(forKey: "fraktur") == true ? .fraktur : .helvetica)
    }

    func save() {
        Self.defaults?.set(face == .fraktur, forKey: "fraktur")
        Self.defaults?.synchronize()
    }
}
