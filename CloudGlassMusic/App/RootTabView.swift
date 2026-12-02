import SwiftUI

struct RootTabView: View {
    let api: NetEaseAPIClient

    @Environment(AuthManager.self) private var auth
    @Environment(AudioPlayerManager.self) private var player

    @State private var selectedTab: AppTab = .home
    @State private var isNowPlayingPresented = false
    @State private var isLoginSheetPresented = false
    @State private var isSettingsPresented = false

    enum AppTab: Hashable {
        case home
        case discover
        case library
        case search
    }

    var body: some View {
        Group {
            #if compiler(>=6.2)
            if #available(iOS 26.0, *) {
                ios26TabView
            } else {
                legacyTabView
            }
            #else
            legacyTabView
            #endif
        }
        .fullScreenCover(isPresented: $isNowPlayingPresented) {
            NowPlayingSheet()
        }
        .sheet(isPresented: $isLoginSheetPresented) {
            LoginSheetView()
        }
        .sheet(isPresented: $isSettingsPresented) {
            SettingsSheetView(api: api, onShowLogin: {
                isSettingsPresented = false
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.35) {
                    isLoginSheetPresented = true
                }
            })
        }
    }

    #if compiler(>=6.2)
    @available(iOS 26.0, *)
    private var ios26TabView: some View {
        TabView(selection: $selectedTab) {
            Tab("主页", systemImage: "house.fill", value: AppTab.home) {
                HomeView(
                    api: api,
                    onShowLogin: { isLoginSheetPresented = true },
                    onShowSettings: { isSettingsPresented = true }
                )
            }

            Tab("新发现", systemImage: "square.grid.2x2.fill", value: AppTab.discover) {
                DiscoverView(api: api)
            }

            Tab("资料库", systemImage: "music.note.list", value: AppTab.library) {
                LibraryView(
                    api: api,
                    onShowLogin: { isLoginSheetPresented = true }
                )
            }

            Tab("搜索", systemImage: "magnifyingglass", value: AppTab.search, role: .search) {
                SearchView(api: api)
            }
        }
        .tabBarMinimizeBehavior(.onScrollDown)
        .tabViewBottomAccessory {
            MiniPlayerView(isEmbeddedInAccessory: true) {
                isNowPlayingPresented = true
            }
        }
    }
    #endif

    private var legacyTabView: some View {
        ZStack(alignment: .bottom) {
            TabView(selection: $selectedTab) {
                HomeView(
                    api: api,
                    onShowLogin: { isLoginSheetPresented = true },
                    onShowSettings: { isSettingsPresented = true }
                )
                .tabItem {
                    Label("主页", systemImage: "house.fill")
                }
                .tag(AppTab.home)

                DiscoverView(api: api)
                    .tabItem {
                        Label("新发现", systemImage: "square.grid.2x2.fill")
                    }
                    .tag(AppTab.discover)

                LibraryView(
                    api: api,
                    onShowLogin: { isLoginSheetPresented = true }
                )
                .tabItem {
                    Label("资料库", systemImage: "music.note.list")
                }
                .tag(AppTab.library)

                SearchView(api: api)
                    .tabItem {
                        Label("搜索", systemImage: "magnifyingglass")
                    }
                    .tag(AppTab.search)
            }

            // Floating Apple Music Liquid Glass Mini Player above Tab Bar
            MiniPlayerView(isEmbeddedInAccessory: false) {
                isNowPlayingPresented = true
            }
            .padding(.horizontal, 12)
            .padding(.bottom, 58)
        }
    }
}
