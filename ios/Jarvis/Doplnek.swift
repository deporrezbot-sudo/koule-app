import SwiftUI

enum Doplnek {
    static let nazev = "", kratce = "", znak = "square"
    @MainActor static func hodnota() -> String? { nil }
    @MainActor static func obrazovka() -> AnyView { AnyView(EmptyView()) }
}
