import Foundation

/// 服务器地址管理。
///
/// 设计目标：**换服务器不用重新签名**。
///   App 里只存一个「基础地址」（如 http://120.26.5.16 或 https://www.xxx.me），
///   换服务器时在 App 内改这个地址即可，不需要重新打包。
///
/// 页路径固定为 `/preview/shop.html`，用户只需要填域名/IP。
enum ServerConfig {

    /// UserDefaults 里存基础地址的 key
    private static let KEY = "xy_server_base"

    /// 出厂默认地址（域名下来后改这里）
    static let DEFAULT_BASE = "http://120.26.5.16"

    /// 页面路径
    static let PAGE_PATH = "/preview/shop.html"

    /// 当前基础地址（去掉尾部斜杠）
    static var base: String {
        get {
            let s = UserDefaults.standard.string(forKey: KEY) ?? ""
            return s.isEmpty ? DEFAULT_BASE : s
        }
        set {
            let v = normalize(newValue)
            if v.isEmpty {
                UserDefaults.standard.removeObject(forKey: KEY)
            } else {
                UserDefaults.standard.set(v, forKey: KEY)
            }
        }
    }

    /// 是否用户改过（false = 还在用出厂默认）
    static var isCustomized: Bool {
        let s = UserDefaults.standard.string(forKey: KEY) ?? ""
        return !s.isEmpty
    }

    /// 完整页面地址
    static var pageURL: URL? {
        return URL(string: base + PAGE_PATH)
    }

    /// 规范化用户输入：
    ///   "120.26.5.16"            -> "http://120.26.5.16"
    ///   "http://x.com/"          -> "http://x.com"
    ///   "https://x.com/preview/" -> "https://x.com"（去掉多余路径）
    ///   "x.com/preview/shop.html"-> "https://x.com"
    static func normalize(_ raw: String) -> String {
        var s = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        if s.isEmpty { return "" }

        // 补 scheme
        let lower = s.lowercased()
        if !lower.hasPrefix("http://") && !lower.hasPrefix("https://") {
            // 局域网 IP / localhost 用 http，公网域名用 https
            if isLikelyLocal(s) {
                s = "http://" + s
            } else {
                s = "https://" + s
            }
        }

        // 去掉尾部斜杠
        while s.hasSuffix("/") {
            s.removeLast()
        }

        // 去掉用户误填的页面路径
        for suffix in ["/preview/shop.html", "/preview/index.html", "/preview", "/admin"] {
            if s.lowercased().hasSuffix(suffix) {
                s = String(s.dropLast(suffix.count))
                break
            }
        }
        while s.hasSuffix("/") {
            s.removeLast()
        }

        return s
    }

    /// 判断是不是本地/局域网地址
    private static func isLikelyLocal(_ s: String) -> Bool {
        let host = s.split(separator: "/").first.map(String.init) ?? s
        let name = host.split(separator: ":").first.map(String.init) ?? host
        if name == "localhost" || name == "127.0.0.1" { return true }

        // IPv4 私网段
        let parts = name.split(separator: ".").compactMap { Int($0) }
        if parts.count == 4 {
            if parts[0] == 10 { return true }
            if parts[0] == 192 && parts[1] == 168 { return true }
            if parts[0] == 172 && parts[1] >= 16 && parts[1] <= 31 { return true }
            // 纯 IP（含公网）也按 http 处理——这类部署通常还没上证书
            return true
        }
        return false
    }

    /// 恢复出厂默认
    static func reset() {
        UserDefaults.standard.removeObject(forKey: KEY)
    }
}
