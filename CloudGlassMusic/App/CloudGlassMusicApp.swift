import SwiftUI

@main
struct CloudGlassMusicApp: App {
    private let apiClient: NetEaseAPIClient
    @State private var authManager: AuthManager
    @State private var playerManager: AudioPlayerManager

    init() {
        let client = NetEaseAPIClient()
        self.apiClient = client
        self._authManager = State(initialValue: AuthManager(api: client))
        self._playerManager = State(initialValue: AudioPlayerManager(api: client))
    }

    var body: some Scene {
        WindowGroup {
            RootTabView(api: apiClient)
                .environment(authManager)
                .environment(playerManager)
                .tint(AppTheme.accent)
                .task {
                    await authManager.restoreSessionIfPossible()
                }
        }
    }
}
