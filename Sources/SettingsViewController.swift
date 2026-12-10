import UIKit

/// 服务器设置页。
///
/// 打开方式：
///   ① 首次启动、还没配过地址时自动弹出
///   ② 之后长按页面右上角 1.5 秒随时可以再打开
///
/// 改完点「保存并加载」→ 立刻生效，**不需要重新签名**。
final class SettingsViewController: UIViewController, UITextFieldDelegate {

    /// 保存后回调（带新的基础地址）
    var onSave: ((String) -> Void)?

    /// 是否允许取消（首次启动时必须先配一个）
    var cancellable: Bool = true

    private let card = UIView()
    private let titleLabel = UILabel()
    private let subtitleLabel = UILabel()
    private let field = UITextField()
    private let hintLabel = UILabel()
    private let statusLabel = UILabel()
    private let saveButton = UIButton(type: .system)
    private let resetButton = UIButton(type: .system)
    private let testButton = UIButton(type: .system)
    private let cancelButton = UIButton(type: .system)
    private let spinner = UIActivityIndicatorView(style: .medium)

    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = UIColor.black.withAlphaComponent(0.55)

        buildUI()
        field.text = ServerConfig.base
        updateStatus("当前：\(ServerConfig.base)", ok: true)

        // 点空白收起键盘
        let tap = UITapGestureRecognizer(target: self, action: #selector(backgroundTapped))
        tap.cancelsTouchesInView = false
        view.addGestureRecognizer(tap)
    }

    override func viewDidAppear(_ animated: Bool) {
        super.viewDidAppear(animated)
        field.becomeFirstResponder()
    }

    // MARK: - UI

    private func buildUI() {
        card.backgroundColor = .white
        card.layer.cornerRadius = 20
        card.layer.cornerCurve = .continuous
        card.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(card)

        titleLabel.text = "服务器设置"
        titleLabel.font = .boldSystemFont(ofSize: 20)
        titleLabel.textColor = UIColor(red: 0.13, green: 0.19, blue: 0.16, alpha: 1)
        titleLabel.translatesAutoresizingMaskIntoConstraints = false
        card.addSubview(titleLabel)

        subtitleLabel.text = "填写服务器地址（域名或 IP）。换服务器时改这里就行，不用重新安装 App。"
        subtitleLabel.font = .systemFont(ofSize: 13)
        subtitleLabel.textColor = UIColor(red: 0.45, green: 0.52, blue: 0.48, alpha: 1)
        subtitleLabel.numberOfLines = 0
        subtitleLabel.translatesAutoresizingMaskIntoConstraints = false
        card.addSubview(subtitleLabel)

        field.placeholder = "例如 120.26.5.16 或 www.example.me"
        field.borderStyle = .none
        field.backgroundColor = UIColor(red: 0.96, green: 0.97, blue: 0.96, alpha: 1)
        field.layer.cornerRadius = 12
        field.layer.borderWidth = 1
        field.layer.borderColor = UIColor(red: 0.86, green: 0.90, blue: 0.87, alpha: 1).cgColor
        field.font = .systemFont(ofSize: 16)
        field.autocapitalizationType = .none
        field.autocorrectionType = .no
        field.keyboardType = .URL
        field.returnKeyType = .done
        field.clearButtonMode = .whileEditing
        field.delegate = self
        field.leftView = UIView(frame: CGRect(x: 0, y: 0, width: 12, height: 1))
        field.leftViewMode = .always
        field.translatesAutoresizingMaskIntoConstraints = false
        card.addSubview(field)

        hintLabel.text = "地址会自动补全成 \(ServerConfig.PAGE_PATH)"
        hintLabel.font = .systemFont(ofSize: 11)
        hintLabel.textColor = UIColor(red: 0.60, green: 0.65, blue: 0.62, alpha: 1)
        hintLabel.numberOfLines = 0
        hintLabel.translatesAutoresizingMaskIntoConstraints = false
        card.addSubview(hintLabel)

        statusLabel.font = .systemFont(ofSize: 12)
        statusLabel.numberOfLines = 0
        statusLabel.translatesAutoresizingMaskIntoConstraints = false
        card.addSubview(statusLabel)

        spinner.hidesWhenStopped = true
        spinner.translatesAutoresizingMaskIntoConstraints = false
        card.addSubview(spinner)

        styleButton(saveButton, title: "保存并加载", primary: true)
        saveButton.addTarget(self, action: #selector(saveTapped), for: .touchUpInside)

        styleButton(testButton, title: "测试连接", primary: false)
        testButton.addTarget(self, action: #selector(testTapped), for: .touchUpInside)

        styleButton(resetButton, title: "恢复默认", primary: false)
        resetButton.addTarget(self, action: #selector(resetTapped), for: .touchUpInside)

        styleButton(cancelButton, title: "取消", primary: false)
        cancelButton.addTarget(self, action: #selector(cancelTapped), for: .touchUpInside)
        cancelButton.isHidden = !cancellable

        let row = UIStackView(arrangedSubviews: [testButton, resetButton, cancelButton])
        row.axis = .horizontal
        row.distribution = .fillEqually
        row.spacing = 10
        row.translatesAutoresizingMaskIntoConstraints = false
        card.addSubview(row)

        saveButton.translatesAutoresizingMaskIntoConstraints = false
        card.addSubview(saveButton)

        NSLayoutConstraint.activate([
            card.centerYAnchor.constraint(equalTo: view.centerYAnchor),
            card.leadingAnchor.constraint(equalTo: view.leadingAnchor, constant: 24),
            card.trailingAnchor.constraint(equalTo: view.trailingAnchor, constant: -24),

            titleLabel.topAnchor.constraint(equalTo: card.topAnchor, constant: 24),
            titleLabel.leadingAnchor.constraint(equalTo: card.leadingAnchor, constant: 22),
            titleLabel.trailingAnchor.constraint(equalTo: card.trailingAnchor, constant: -22),

            subtitleLabel.topAnchor.constraint(equalTo: titleLabel.bottomAnchor, constant: 8),
            subtitleLabel.leadingAnchor.constraint(equalTo: titleLabel.leadingAnchor),
            subtitleLabel.trailingAnchor.constraint(equalTo: titleLabel.trailingAnchor),

            field.topAnchor.constraint(equalTo: subtitleLabel.bottomAnchor, constant: 18),
            field.leadingAnchor.constraint(equalTo: titleLabel.leadingAnchor),
            field.trailingAnchor.constraint(equalTo: titleLabel.trailingAnchor),
            field.heightAnchor.constraint(equalToConstant: 46),

            hintLabel.topAnchor.constraint(equalTo: field.bottomAnchor, constant: 8),
            hintLabel.leadingAnchor.constraint(equalTo: titleLabel.leadingAnchor),
            hintLabel.trailingAnchor.constraint(equalTo: titleLabel.trailingAnchor),

            statusLabel.topAnchor.constraint(equalTo: hintLabel.bottomAnchor, constant: 12),
            statusLabel.leadingAnchor.constraint(equalTo: titleLabel.leadingAnchor),
            statusLabel.trailingAnchor.constraint(equalTo: titleLabel.trailingAnchor),

            spinner.centerYAnchor.constraint(equalTo: statusLabel.centerYAnchor),
            spinner.trailingAnchor.constraint(equalTo: titleLabel.trailingAnchor),

            saveButton.topAnchor.constraint(equalTo: statusLabel.bottomAnchor, constant: 16),
            saveButton.leadingAnchor.constraint(equalTo: titleLabel.leadingAnchor),
            saveButton.trailingAnchor.constraint(equalTo: titleLabel.trailingAnchor),
            saveButton.heightAnchor.constraint(equalToConstant: 48),

            row.topAnchor.constraint(equalTo: saveButton.bottomAnchor, constant: 10),
            row.leadingAnchor.constraint(equalTo: titleLabel.leadingAnchor),
            row.trailingAnchor.constraint(equalTo: titleLabel.trailingAnchor),
            row.heightAnchor.constraint(equalToConstant: 40),
            row.bottomAnchor.constraint(equalTo: card.bottomAnchor, constant: -22),
        ])
    }

    private func styleButton(_ b: UIButton, title: String, primary: Bool) {
        b.setTitle(title, for: .normal)
        b.titleLabel?.font = .systemFont(ofSize: primary ? 16 : 14, weight: primary ? .semibold : .regular)
        b.layer.cornerRadius = 12
        b.layer.cornerCurve = .continuous
        if primary {
            b.backgroundColor = UIColor(red: 0.267, green: 0.467, blue: 0.318, alpha: 1)
            b.setTitleColor(.white, for: .normal)
        } else {
            b.backgroundColor = UIColor(red: 0.96, green: 0.97, blue: 0.96, alpha: 1)
            b.setTitleColor(UIColor(red: 0.27, green: 0.35, blue: 0.30, alpha: 1), for: .normal)
        }
    }

    private func updateStatus(_ text: String, ok: Bool) {
        statusLabel.text = text
        statusLabel.textColor = ok
            ? UIColor(red: 0.27, green: 0.47, blue: 0.32, alpha: 1)
            : UIColor(red: 0.76, green: 0.24, blue: 0.20, alpha: 1)
    }

    // MARK: - Actions

    @objc private func backgroundTapped() {
        if !cancellable && !ServerConfig.isCustomized {
            return   // 首次启动必须先配
        }
        view.endEditing(true)
    }

    @objc private func saveTapped() {
        view.endEditing(true)
        let v = ServerConfig.normalize(field.text ?? "")
        guard !v.isEmpty, URL(string: v) != nil else {
            updateStatus("地址格式不对，检查一下", ok: false)
            return
        }
        ServerConfig.base = v
        updateStatus("已保存：\(v)", ok: true)
        onSave?(v)
        dismiss(animated: true)
    }

    @objc private func resetTapped() {
        ServerConfig.reset()
        field.text = ServerConfig.base
        updateStatus("已恢复默认：\(ServerConfig.base)", ok: true)
    }

    @objc private func cancelTapped() {
        dismiss(animated: true)
    }

    @objc private func testTapped() {
        view.endEditing(true)
        let v = ServerConfig.normalize(field.text ?? "")
        guard !v.isEmpty, let u = URL(string: v + "/api/health") else {
            updateStatus("地址格式不对", ok: false)
            return
        }
        spinner.startAnimating()
        updateStatus("测试中…", ok: true)

        var req = URLRequest(url: u)
        req.timeoutInterval = 8
        req.cachePolicy = .reloadIgnoringLocalCacheData

        URLSession.shared.dataTask(with: req) { [weak self] data, resp, err in
            DispatchQueue.main.async {
                guard let self = self else { return }
                self.spinner.stopAnimating()
                if let err = err {
                    self.updateStatus("连不上：\(err.localizedDescription)", ok: false)
                    return
                }
                let code = (resp as? HTTPURLResponse)?.statusCode ?? 0
                if code == 200 {
                    self.updateStatus("连接正常（HTTP 200）", ok: true)
                } else {
                    self.updateStatus("服务器返回 \(code)", ok: false)
                }
            }
        }.resume()
    }

    // MARK: - UITextFieldDelegate

    func textFieldShouldReturn(_ textField: UITextField) -> Bool {
        saveTapped()
        return true
    }
}
