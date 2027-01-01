import SwiftUI
import WebKit
import UIKit
import UniformTypeIdentifiers

// H4 Mirage Launcher v2 — por H4YZ1N
// Realidade: Mirage Realms é cliente Java (desktop, JRE 21/LWJGL) e Android (APK).
// Sem código-fonte não há port iOS; iOS bloqueia JIT e não roda APK/.so Android.
// Este app: 1) joga o jogo REAL via stream do teu PC/nuvem (URL salva, tela cheia)
//            2) treino offline original (refeito, NÃO é o Mirage, sem assets dele)
//            3) verificador de Mirage.jar/APK importado (lê estrutura, não executa)
//            4) links oficiais. Nenhum asset do jogo embutido.

struct StreamWeb: UIViewRepresentable {
    let url: URL
    func makeUIView(context: Context) -> WKWebView {
        let c = WKWebViewConfiguration()
        c.allowsInlineMediaPlayback = true
        c.mediaTypesRequiringUserActionForPlayback = []
        c.websiteDataStore = .default()
        let w = WKWebView(frame: .zero, configuration: c)
        w.backgroundColor = .black
        w.load(URLRequest(url: url))
        return w
    }
    func updateUIView(_ v: WKWebView, context: Context) {}
}

struct StreamView: View {
    let url: URL
    @Environment(\.dismiss) var dismiss
    var body: some View {
        ZStack(alignment: .topLeading) {
            StreamWeb(url: url).ignoresSafeArea()
            Button("✕ Sair") { dismiss() }
                .padding(8).background(Color.black.opacity(0.6)).foregroundColor(.orange)
                .cornerRadius(10).padding(10)
        }
    }
}

// MARK: - Treino offline original (tile RPG simples, arte por código)
struct Enemy: Identifiable { let id = UUID(); var x: Int; var y: Int; var hp: Int }
struct TrainingView: View {
    @State private var px = 7, py = 5, hp = 100, gold = 0, msg = "Derrote os slimes!"
    @State private var enemies = [Enemy(x: 3, y: 3, hp: 30), Enemy(x: 11, y: 4, hp: 30), Enemy(x: 7, y: 8, hp: 45)]
    let cols = 15, rows = 10
    func move(_ dx: Int, _ dy: Int) {
        px = min(max(px + dx, 0), cols - 1); py = min(max(py + dy, 0), rows - 1)
        for i in enemies.indices where abs(enemies[i].x - px) + abs(enemies[i].y - py) == 1 {
            hp -= 5; msg = "Slime te acertou! HP \(hp)"
        }
        if hp <= 0 { hp = 100; gold = max(gold - 20, 0); px = 7; py = 5; msg = "Você caiu e renasceu na vila." }
    }
    func attack() {
        var hit = false
        for i in enemies.indices where abs(enemies[i].x - px) + abs(enemies[i].y - py) <= 1 && enemies[i].hp > 0 {
            enemies[i].hp -= 15; hit = true
            if enemies[i].hp <= 0 { gold += 25; msg = "Slime derrotado! +25 ouro" }
            else { msg = "Acertou! Slime HP \(enemies[i].hp)" }
        }
        if !hit { msg = "Nenhum inimigo perto." }
        if enemies.allSatisfy({ $0.hp <= 0 }) {
            enemies = [Enemy(x: Int.random(in: 1...13), y: Int.random(in: 1...8), hp: 40),
                       Enemy(x: Int.random(in: 1...13), y: Int.random(in: 1...8), hp: 40)]
            msg = "Nova onda de slimes!"
        }
    }
    var body: some View {
        VStack(spacing: 10) {
            Text("TREINO OFFLINE — refeito, não é o Mirage").font(.caption).foregroundColor(.orange)
            Text("HP \(hp)   Ouro \(gold)").foregroundColor(.white).bold()
            Canvas { ctx, size in
                let tw = size.width / CGFloat(cols), th = size.height / CGFloat(rows)
                for y in 0..<rows { for x in 0..<cols {
                    let r = CGRect(x: CGFloat(x) * tw, y: CGFloat(y) * th, width: tw - 1, height: th - 1)
                    ctx.fill(Path(r), with: .color((x + y) % 2 == 0 ? Color(red: 0.13, green: 0.35, blue: 0.16) : Color(red: 0.16, green: 0.42, blue: 0.19)))
                } }
                for e in enemies where e.hp > 0 {
                    let r = CGRect(x: CGFloat(e.x) * tw + 3, y: CGFloat(e.y) * th + 3, width: tw - 6, height: th - 6)
                    ctx.fill(Path(ellipseIn: r), with: .color(.purple))
                }
                let pr = CGRect(x: CGFloat(px) * tw + 2, y: CGFloat(py) * th + 2, width: tw - 4, height: th - 4)
                ctx.fill(Path(roundedRect: pr, cornerRadius: 6), with: .color(.orange))
            }
            .frame(height: 300).cornerRadius(12)
            Text(msg).foregroundColor(.gray).font(.caption)
            HStack(spacing: 14) {
                VStack(spacing: 6) {
                    Button("▲") { move(0, -1) }
                    HStack(spacing: 6) { Button("◀") { move(-1, 0) }; Button("▶") { move(1, 0) } }
                    Button("▼") { move(0, 1) }
                }.font(.title2)
                Button("⚔ ATACAR") { attack() }
                    .padding().background(Color.orange).foregroundColor(.black).cornerRadius(14).bold()
            }
        }.padding().background(Color.black)
    }
}

// MARK: - Verificador JAR/APK (estrutura ZIP, sem executar)
func inspectClient(_ url: URL) -> String {
    guard url.startAccessingSecurityScopedResource() else { return "Sem acesso ao arquivo." }
    defer { url.stopAccessingSecurityScopedResource() }
    guard let data = try? Data(contentsOf: url) else { return "Não consegui ler." }
    let mb = Double(data.count) / 1_048_576
    var names: [String] = []
    let bytes = [UInt8](data.prefix(20_000_000))
    var i = 0
    while i + 30 < bytes.count && names.count < 4000 {
        if bytes[i] == 0x50 && bytes[i+1] == 0x4B && bytes[i+2] == 0x03 && bytes[i+3] == 0x04 {
            let nlen = Int(bytes[i+26]) | (Int(bytes[i+27]) << 8)
            if nlen > 0 && i + 30 + nlen <= bytes.count {
                names.append(String(bytes: bytes[(i+30)..<(i+30+nlen)], encoding: .utf8) ?? "?")
            }
            i += 30 + max(nlen, 1)
        } else { i += 1 }
    }
    let classes = names.filter { $0.hasSuffix(".class") }.count
    let dex = names.filter { $0.hasSuffix(".dex") }.count
    let natives = names.filter { $0.hasSuffix(".so") || $0.hasSuffix(".dll") || $0.hasSuffix(".dylib") }
    var s = "\(url.lastPathComponent) — \(String(format: "%.1f", mb)) MB\nEntradas lidas: \(names.count) · .class: \(classes) · .dex: \(dex)\nNativas: \(natives.prefix(6).joined(separator: ", "))\n\n"
    if dex > 0 { s += "É APK Android: iPhone não executa APK/.so Android. Caminho real: stream do PC/nuvem." }
    else if classes > 0 { s += "É cliente Java: precisa JVM+LWJGL desktop. iOS bloqueia JIT e não tem essas nativas; sem código-fonte não vira IPA jogável. Caminho real: rodar no PC e streamar pra cá." }
    else { s += "Não parece JAR/APK do jogo." }
    return s
}

struct ContentView: View {
    @AppStorage("streamURL") private var streamURL = ""
    @State private var showStream = false
    @State private var showTraining = false
    @State private var showImporter = false
    @State private var report = ""
    var validURL: URL? {
        let t = streamURL.trimmingCharacters(in: .whitespaces)
        guard let u = URL(string: t), u.scheme == "http" || u.scheme == "https" else { return nil }
        return u
    }
    func open(_ s: String) { if let u = URL(string: s) { UIApplication.shared.open(u) } }
    var body: some View {
        NavigationView {
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    Text("H4 MIRAGE").font(.largeTitle).bold().foregroundColor(.orange)
                    Text("Launcher pra jogar Mirage Realms no iPhone. O jogo é Java/Android e não tem versão iOS: aqui você joga o jogo REAL via stream do teu PC (Java 21 + Mirage.jar + Sunshine/Moonlight ou serviço de nuvem), tela cheia.")
                        .foregroundColor(.gray).font(.subheadline)
                    Text("1 · JOGAR (stream)").bold().foregroundColor(.white)
                    TextField("URL do stream (ex.: https://teu-pc:47990)", text: $streamURL)
                        .textFieldStyle(.roundedBorder).autocapitalization(.none).keyboardType(.URL)
                    Button("▶ JOGAR TELA CHEIA") { showStream = true }
                        .disabled(validURL == nil)
                        .frame(maxWidth: .infinity).padding()
                        .background(validURL == nil ? Color.gray : Color.orange)
                        .foregroundColor(.black).cornerRadius(14).bold()
                    Text("No PC: instala Java 21, baixa o Mirage.jar oficial, abre o jogo e streama com Sunshine (grátis); no iPhone usa a URL/pareamento do Moonlight ou cola aqui a URL web do teu stream.")
                        .foregroundColor(.gray).font(.caption)
                    Divider().background(Color.gray)
                    Text("2 · TREINO OFFLINE").bold().foregroundColor(.white)
                    Button("⚔ Abrir treino (refeito, não é o Mirage)") { showTraining = true }
                        .frame(maxWidth: .infinity).padding().background(Color.white.opacity(0.12))
                        .foregroundColor(.white).cornerRadius(14)
                    Divider().background(Color.gray)
                    Text("3 · VERIFICAR CLIENTE").bold().foregroundColor(.white)
                    Button("📦 Importar Mirage.jar / APK e verificar") { showImporter = true }
                        .frame(maxWidth: .infinity).padding().background(Color.white.opacity(0.12))
                        .foregroundColor(.white).cornerRadius(14)
                    if !report.isEmpty {
                        Text(report).foregroundColor(.orange).font(.caption)
                            .padding().background(Color.white.opacity(0.08)).cornerRadius(12)
                    }
                    Divider().background(Color.gray)
                    Text("OFICIAL").bold().foregroundColor(.white)
                    Button("Download oficial (PC/Android/Java)") { open("https://www.miragerealms.co.uk/play/") }
                    Button("Cliente Java (JRE 21)") { open("https://www.miragerealms.co.uk/java-client/") }
                    Button("Google Play (Android)") { open("https://play.google.com/store/apps/details?id=com.foxcake.mirage.android") }
                    Text("© H4YZ1N · @xzfelipezs · sem assets do jogo embutidos")
                        .foregroundColor(.gray).font(.caption2)
                }.padding()
            }
            .background(Color.black.ignoresSafeArea())
            .navigationBarHidden(true)
        }
        .navigationViewStyle(.stack)
        .fullScreenCover(isPresented: $showStream) {
            if let u = validURL { StreamView(url: u) }
        }
        .sheet(isPresented: $showTraining) { TrainingView() }
        .fileImporter(isPresented: $showImporter, allowedContentTypes: [.data]) { result in
            if case .success(let url) = result { report = inspectClient(url) }
        }
    }
}

@main struct H4MirageApp: App {
    var body: some Scene { WindowGroup { ContentView() } }
}
