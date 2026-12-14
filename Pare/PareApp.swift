import SwiftUI

@main
struct PareApp: App {
    @State private var library = PhotoLibrary()
    @State private var pro = ProStore()

    var body: some Scene {
        WindowGroup {
            ContentView()
                .environment(library)
                .environment(pro)
        }
    }
}
