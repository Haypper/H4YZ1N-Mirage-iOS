import SwiftUI
import WebKit
// H4 Reinos da Miragem — tile RPG original refeito por H4YZ1N. Nao e o Mirage Realms, sem assets dele.
struct GameWeb: UIViewRepresentable {
    func makeUIView(context: Context) -> WKWebView {
        let c = WKWebViewConfiguration(); c.allowsInlineMediaPlayback = true
        c.mediaTypesRequiringUserActionForPlayback = []; c.websiteDataStore = .default()
        let w = WKWebView(frame: .zero, configuration: c); w.backgroundColor = .black
        w.scrollView.isScrollEnabled = false
        if let u = Bundle.main.url(forResource: "index", withExtension: "html") {
            w.loadFileURL(u, allowingReadAccessTo: u.deletingLastPathComponent())
        }
        return w
    }
    func updateUIView(_ v: WKWebView, context: Context) {}
}
struct ContentView: View { var body: some View { GameWeb().ignoresSafeArea() } }
@main struct H4MiragemApp: App { var body: some Scene { WindowGroup { ContentView() } } }
