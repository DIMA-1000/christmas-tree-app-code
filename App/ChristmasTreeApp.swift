import SwiftUI

/// Приложение для украшения ёлки.
@main
struct ChristmasTreeApp: App {
    private let catalog: Catalog

    init() {
        catalog = Catalog.load(ArtStore.shared.catalogURL)
        #if DEBUG
        Demo.prepare(catalog)
        #endif
    }

    var body: some Scene { WindowGroup { RootView(catalog: catalog) } }
}
