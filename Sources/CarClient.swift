import Foundation
import Combine
import CoreGraphics

struct CarScreen: Identifiable, Hashable {
    let id: Int
    let name: String
    var w: Int = 2560
    var h: Int = 1440
}

struct CarApp: Identifiable, Hashable {
    let pkg: String
    let label: String
    var id: String { pkg }
}

/// 与车机 daemon 的 HTTP 接口约定的客户端
/// GET  /ping                       -> {"ok":true,"screens":[{"id":0,"name":"前排中控","w":2560,"h":1440},...]}
/// POST /tap    {"d":0,"x":..,"y":..}
/// POST /swipe  {"d":0,"x1":..,"y1":..,"x2":..,"y2":..,"ms":200}
/// POST /key    {"d":0,"code":4}
/// GET  /apps?d=0                   -> {"apps":[{"pkg":"..","label":".."}]}
/// POST /launch {"d":0,"pkg":".."}
/// POST /home   {"d":0}
/// GET  /stream?d=0                 -> multipart/x-mixed-replace (JPEG 帧)
final class CarClient: ObservableObject {
    @Published var base: String {
        didSet { UserDefaults.standard.set(base, forKey: "base") }
    }
    @Published var target: Int {
        didSet { UserDefaults.standard.set(target, forKey: "target") }
    }
    @Published var screens: [CarScreen] = [
        CarScreen(id: 0, name: "前排中控", w: 2560, h: 1440),
        CarScreen(id: 2, name: "后排娱乐屏", w: 2560, h: 1440),
        CarScreen(id: 3, name: "仪表屏", w: 1920, h: 720)
    ]
    @Published var apps: [CarApp] = []
    @Published var status: String = "未连接"
    @Published var connected: Bool = false

    private let session: URLSession

    init() {
        base = UserDefaults.standard.string(forKey: "base") ?? "http://192.168.1.100:8899"
        target = UserDefaults.standard.object(forKey: "target") as? Int ?? 0
        let cfg = URLSessionConfiguration.default
        cfg.timeoutIntervalForRequest = 4
        cfg.waitsForConnectivity = false
        session = URLSession(configuration: cfg)
    }

    var screenSize: CGSize {
        if let s = screens.first(where: { $0.id == target }), s.w > 0, s.h > 0 {
            return CGSize(width: s.w, height: s.h)
        }
        return CGSize(width: 2560, height: 1440)
    }

    var streamURL: URL? {
        URL(string: base + "/stream?d=\(target)")
    }

    // MARK: - 基础请求

    private func url(_ path: String) -> URL? {
        URL(string: base + path)
    }

    private func post(_ path: String, _ body: [String: Any], done: ((Bool) -> Void)? = nil) {
        guard let u = url(path) else { done?(false); return }
        var req = URLRequest(url: u)
        req.httpMethod = "POST"
        req.setValue("application/json", forHTTPHeaderField: "Content-Type")
        req.httpBody = try? JSONSerialization.data(withJSONObject: body)
        session.dataTask(with: req) { _, resp, err in
            let code = (resp as? HTTPURLResponse)?.statusCode ?? 0
            let ok = err == nil && code >= 200 && code < 300
            if let done = done { DispatchQueue.main.async { done(ok) } }
        }.resume()
    }

    private func get(_ path: String, done: @escaping (Data?) -> Void) {
        guard let u = url(path) else { done(nil); return }
        session.dataTask(with: u) { data, resp, err in
            let code = (resp as? HTTPURLResponse)?.statusCode ?? 0
            let ok = err == nil && code >= 200 && code < 300
            DispatchQueue.main.async { done(ok ? data : nil) }
        }.resume()
    }

    // MARK: - 连接

    func ping() {
        status = "连接中…"
        get("/ping") { [weak self] data in
            guard let self = self else { return }
            guard let data = data,
                  let obj = try? JSONSerialization.jsonObject(with: data) as? [String: Any] else {
                self.connected = false
                self.status = "连不上 \(self.base)"
                return
            }
            if let list = obj["screens"] as? [[String: Any]] {
                var out: [CarScreen] = []
                for it in list {
                    guard let id = it["id"] as? Int else { continue }
                    let name = (it["name"] as? String) ?? "屏幕\(id)"
                    let w = (it["w"] as? Int) ?? 2560
                    let h = (it["h"] as? Int) ?? 1440
                    out.append(CarScreen(id: id, name: name, w: w, h: h))
                }
                if !out.isEmpty {
                    self.screens = out
                    if !out.contains(where: { $0.id == self.target }) {
                        self.target = out[0].id
                    }
                }
            }
            self.connected = true
            self.status = "已连接"
            self.loadApps()
        }
    }

    // MARK: - 触控与按键

    func tap(x: CGFloat, y: CGFloat) {
        post("/tap", ["d": target, "x": Int(x), "y": Int(y)])
    }

    func swipe(from a: CGPoint, to b: CGPoint) {
        let dist = hypot(b.x - a.x, b.y - a.y)
        let ms = max(80, min(600, Int(dist / 2)))
        post("/swipe", ["d": target,
                        "x1": Int(a.x), "y1": Int(a.y),
                        "x2": Int(b.x), "y2": Int(b.y),
                        "ms": ms])
    }

    func key(_ code: Int) {
        post("/key", ["d": target, "code": code])
    }

    func home() {
        post("/home", ["d": target])
    }

    func launch(_ pkg: String) {
        post("/launch", ["d": target, "pkg": pkg])
    }

    func loadApps() {
        get("/apps?d=\(target)") { [weak self] data in
            guard let self = self, let data = data else { return }
            guard let obj = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
                  let list = obj["apps"] as? [[String: Any]] else { return }
            var out: [CarApp] = []
            for it in list {
                guard let pkg = it["pkg"] as? String else { continue }
                out.append(CarApp(pkg: pkg, label: (it["label"] as? String) ?? pkg))
            }
            self.apps = out.sorted { $0.label.localizedCompare($1.label) == .orderedAscending }
        }
    }
}

/// Android KeyEvent 常用键值
enum CarKey {
    static let back = 4
    static let home = 3
    static let recents = 187
    static let volDown = 25
    static let volUp = 24
    static let playPause = 85
    static let up = 19
    static let down = 20
    static let left = 21
    static let right = 22
    static let enter = 66
}
