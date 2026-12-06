/// Explicit modal sheet destinations presented from the root flow.
enum AppSheet: String, Identifiable {
    case customLocation

    var id: String { rawValue }
}
