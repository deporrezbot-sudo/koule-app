import Network

enum Sit {
    private static let hlidac: NWPathMonitor = { let m = NWPathMonitor(); m.start(queue: .global(qos: .utility)); return m }()
    static func zacni() { _ = hlidac }
    static var draha: Bool { hlidac.currentPath.isExpensive || hlidac.currentPath.isConstrained }
}
