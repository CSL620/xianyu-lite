import UIKit
import WebKit

@main
class AppDelegate: UIResponder, UIApplicationDelegate {
    var window: UIWindow?

    func application(_ application: UIApplication,
                     didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?) -> Bool {
        let win = UIWindow(frame: UIScreen.main.bounds)
        win.rootViewController = WebViewController()
        win.makeKeyAndVisible()
        window = win
        return true
    }
}

/// 加载线上展示页。
///
/// **地址不写死**：从 ServerConfig 读（存在 UserDefaults）。
///   换服务器时在 App 内改地址即可，不需要重新签名安装。
///
/// 打开设置页的两种方式：
///   ① 首次启动、还没配过地址 → 自动弹出
///   ② 长按页面右上角 3 秒 → 随时打开
final class WebViewController: UIViewController, WKNavigationDelegate, WKUIDelegate {

    private var webView: WKWebView!
    private var spinner: UIActivityIndicatorView!
    private var errorLabel: UILabel!
    private var longPressArea: UIView!

    /// 首次启动的设置页是否已经弹过（防止 viewDidAppear 多次触发重复弹）
    private var didShowFirstRunSettings = false

    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = UIColor(red: 0.949, green: 0.965, blue: 0.953, alpha: 1)

        buildWebView()
        buildOverlays()
        buildLongPressArea()
    }

    override func viewDidAppear(_ animated: Bool) {
        super.viewDidAppear(animated)
        // ★ 必须放在 viewDidAppear：viewDidLoad 里 present 会静默失败 → 白屏
        guard !didShowFirstRunSettings else { return }
        didShowFirstRunSettings = true

        // 先加载页面（用当前地址，没配过就是 DEFAULT_BASE）——
        // 这样即使设置页弹出失败，用户至少能看到页面，不会白屏。
        load()

        // 没配过地址时，再叠一层设置页让用户填
        if !ServerConfig.isCustomized {
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.35) { [weak self] in
                self?.showSettings(auto: true)
            }
        }
    }

    // MARK: - 构建

    private func buildWebView() {
        let config = WKWebViewConfiguration()
        config.allowsInlineMediaPlayback = true
        config.mediaTypesRequiringUserActionForPlayback = []
        config.websiteDataStore = .default()
        // 注入脚本在每次 load() 前动态添加（地址可能被用户改过）

        webView = WKWebView(frame: view.bounds, configuration: config)
        webView.autoresizingMask = [.flexibleWidth, .flexibleHeight]
        webView.navigationDelegate = self
        webView.uiDelegate = self
        webView.allowsBackForwardNavigationGestures = false
        webView.scrollView.contentInsetAdjustmentBehavior = .never
        webView.isOpaque = false
        webView.backgroundColor = .clear
        webView.scrollView.backgroundColor = .clear
        view.addSubview(webView)
    }

    /// 每次加载前重新注入 API 源（用户可能刚改过服务器地址）
    private func injectAPISource() {
        let ucc = webView.configuration.userContentController
        ucc.removeAllUserScripts()
        let js = """
        window.XY_API_ORIGIN = '\(ServerConfig.base)';
        window.XY_API_PROJECT = 'xianyu';
        """
        ucc.addUserScript(
            WKUserScript(source: js, injectionTime: .atDocumentStart, forMainFrameOnly: true)
        )
    }

    private func buildOverlays() {
        spinner = UIActivityIndicatorView(style: .medium)
        spinner.color = UIColor(red: 0.267, green: 0.467, blue: 0.318, alpha: 1)
        spinner.translatesAutoresizingMaskIntoConstraints = false
        spinner.hidesWhenStopped = true
        view.addSubview(spinner)

        errorLabel = UILabel()
        errorLabel.translatesAutoresizingMaskIntoConstraints = false
        errorLabel.textAlignment = .center
        errorLabel.numberOfLines = 0
        errorLabel.textColor = UIColor(red: 0.357, green: 0.502, blue: 0.459, alpha: 1)
        errorLabel.font = UIFont.systemFont(ofSize: 15)
        errorLabel.isHidden = true
        view.addSubview(errorLabel)

        NSLayoutConstraint.activate([
            spinner.centerXAnchor.constraint(equalTo: view.centerXAnchor),
            spinner.centerYAnchor.constraint(equalTo: view.centerYAnchor),
            errorLabel.centerXAnchor.constraint(equalTo: view.centerXAnchor),
            errorLabel.centerYAnchor.constraint(equalTo: view.centerYAnchor),
            errorLabel.widthAnchor.constraint(lessThanOrEqualTo: view.widthAnchor, constant: -48),
        ])
    }

    /// 右上角一块透明长按区域（60x60），长按 1.5 秒打开设置
    private func buildLongPressArea() {
        longPressArea = UIView()
        longPressArea.backgroundColor = .clear
        longPressArea.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(longPressArea)

        NSLayoutConstraint.activate([
            longPressArea.topAnchor.constraint(equalTo: view.safeAreaLayoutGuide.topAnchor),
            longPressArea.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            longPressArea.widthAnchor.constraint(equalToConstant: 64),
            longPressArea.heightAnchor.constraint(equalToConstant: 64),
        ])

        let press = UILongPressGestureRecognizer(target: self, action: #selector(longPressed(_:)))
        press.minimumPressDuration = 3.0
        longPressArea.addGestureRecognizer(press)
    }

    @objc private func longPressed(_ g: UILongPressGestureRecognizer) {
        if g.state == .began {
            UIImpactFeedbackGenerator(style: .medium).impactOccurred()
            showSettings(auto: false)
        }
    }

    // MARK: - 设置页

    private func showSettings(auto: Bool) {
        let vc = SettingsViewController()
        vc.cancellable = !auto
        vc.onSave = { [weak self] base in
            guard let self = self else { return }
            // 用新地址重新加载
            self.reloadWithNewBase(base)
        }
        vc.modalPresentationStyle = .overFullScreen
        vc.modalTransitionStyle = .crossDissolve
        present(vc, animated: true)
    }

    private func reloadWithNewBase(_ base: String) {
        // 清掉旧站的缓存，避免读到上一台服务器的数据
        let store = WKWebsiteDataStore.default()
        store.removeData(ofTypes: WKWebsiteDataStore.allWebsiteDataTypes(),
                         modifiedSince: Date(timeIntervalSince1970: 0)) { [weak self] in
            DispatchQueue.main.async {
                self?.load()
            }
        }
    }

    // MARK: - 加载

    private func load() {
        guard let url = ServerConfig.pageURL else {
            spinner.stopAnimating()
            errorLabel.text = "服务器地址无效\n\n长按右上角可以重新设置"
            errorLabel.isHidden = false
            return
        }
        // ★ 每次加载前重新注入当前地址，确保改过服务器后页面拿到的是新地址
        injectAPISource()

        var req = URLRequest(url: url)
        req.cachePolicy = .reloadIgnoringLocalCacheData
        req.timeoutInterval = 20
        errorLabel.isHidden = true
        spinner.startAnimating()
        webView.load(req)
    }

    override var preferredStatusBarStyle: UIStatusBarStyle { .default }

    // MARK: - WKNavigationDelegate

    func webView(_ webView: WKWebView, didFinish navigation: WKNavigation!) {
        spinner.stopAnimating()
        errorLabel.isHidden = true
    }

    func webView(_ webView: WKWebView, didFail navigation: WKNavigation!, withError error: Error) {
        spinner.stopAnimating()
        showError(error)
    }

    func webView(_ webView: WKWebView, didFailProvisionalNavigation navigation: WKNavigation!, withError error: Error) {
        spinner.stopAnimating()
        showError(error)
    }

    private func showError(_ error: Error) {
        let ns = error as NSError
        if ns.domain == NSURLErrorDomain && ns.code == NSURLErrorCancelled { return }
        let base = ServerConfig.base
        errorLabel.text = "加载失败\n\(ns.localizedDescription)\n\n当前地址：\(base)\n长按右上角可以更换服务器"
        errorLabel.isHidden = false
    }

    // MARK: - target=_blank 在当前 WebView 打开

    func webView(_ webView: WKWebView,
                 createWebViewWith configuration: WKWebViewConfiguration,
                 for navigationAction: WKNavigationAction,
                 windowFeatures: WKWindowFeatures) -> WKWebView? {
        if navigationAction.targetFrame == nil {
            webView.load(navigationAction.request)
        }
        return nil
    }

    // MARK: - 白名单

    func webView(_ webView: WKWebView,
                 decidePolicyFor navigationAction: WKNavigationAction,
                 decisionHandler: @escaping (WKNavigationActionPolicy) -> Void) {
        guard let url = navigationAction.request.url else { decisionHandler(.cancel); return }
        let scheme = url.scheme?.lowercased() ?? ""

        if scheme == "about" {
            decisionHandler(.allow); return
        }

        // 当前配置的服务器域名/IP 一律放行
        if let baseHost = URL(string: ServerConfig.base)?.host,
           let host = url.host,
           host == baseHost {
            decisionHandler(.allow); return
        }

        // 兼容老域名（防止历史链接）
        if scheme == "https", let host = url.host, host.hasSuffix("pulm-ai.work") {
            decisionHandler(.allow); return
        }

        // 站外链接交给系统浏览器
        if scheme == "http" || scheme == "https" {
            UIApplication.shared.open(url, options: [:], completionHandler: nil)
        }
        decisionHandler(.cancel)
    }
}
