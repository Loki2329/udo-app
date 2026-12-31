// Udo for iPhone and iPad: shows udo.spendplane.com full screen, and adds what a website can't do in an app:
// notifications through Apple, saving files, a page for when there is no connection.
import UIKit
import UserNotifications
import WebKit

let home = URL(string: ProcessInfo.processInfo.environment["UDO_URL"] ?? "https://udo.spendplane.com/feed/")!
func isUdo(_ url: URL?) -> Bool { url?.scheme == home.scheme && url?.host == home.host && url?.port == home.port }

@main
final class AppDelegate: UIResponder, UIApplicationDelegate, UNUserNotificationCenterDelegate {
    let screen = WebScreen()

    func application(_ app: UIApplication, didFinishLaunchingWithOptions options: [UIApplication.LaunchOptionsKey: Any]?) -> Bool {
        UNUserNotificationCenter.current().delegate = self
        return true
    }
    func application(_ app: UIApplication, configurationForConnecting session: UISceneSession, options: UIScene.ConnectionOptions) -> UISceneConfiguration {
        let c = UISceneConfiguration(name: nil, sessionRole: session.role)
        c.delegateClass = SceneDelegate.self
        return c
    }

    func application(_ app: UIApplication, didRegisterForRemoteNotificationsWithDeviceToken token: Data) {
        screen.saveNotificationToken(token.map { String(format: "%02x", $0) }.joined())
    }
    func application(_ app: UIApplication, didFailToRegisterForRemoteNotificationsWithError error: Error) {}

    // While Udo is open, the page itself shows what is new.
    func userNotificationCenter(_ c: UNUserNotificationCenter, willPresent n: UNNotification) async -> UNNotificationPresentationOptions { [] }
    func userNotificationCenter(_ c: UNUserNotificationCenter, didReceive r: UNNotificationResponse) async {
        let room = r.notification.request.content.userInfo["room"] as? String ?? ""
        await MainActor.run { screen.openRoom(room) }
    }
}

final class SceneDelegate: UIResponder, UIWindowSceneDelegate {
    var window: UIWindow?
    func scene(_ scene: UIScene, willConnectTo session: UISceneSession, options: UIScene.ConnectionOptions) {
        guard let scene = scene as? UIWindowScene, let app = UIApplication.shared.delegate as? AppDelegate else { return }
        window = UIWindow(windowScene: scene)
        window?.rootViewController = app.screen
        window?.makeKeyAndVisible()
    }
    func sceneDidBecomeActive(_ scene: UIScene) { UNUserNotificationCenter.current().setBadgeCount(0) }
}

final class WebScreen: UIViewController, WKNavigationDelegate, WKUIDelegate, WKDownloadDelegate {
    private var web: WKWebView!
    private let offline = UIStackView()
    private var asked = false
    private var saved: [ObjectIdentifier: URL] = [:]
    private var darkPage = false
    override var preferredStatusBarStyle: UIStatusBarStyle { darkPage ? .lightContent : .darkContent }

    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = UIColor { $0.userInterfaceStyle == .dark ? UIColor(red: 0.082, green: 0.094, blue: 0.086, alpha: 1) : UIColor(red: 0.957, green: 0.945, blue: 0.918, alpha: 1) }
        darkPage = traitCollection.userInterfaceStyle == .dark
        let config = WKWebViewConfiguration()
        config.applicationNameForUserAgent = "UdoApp-iOS/1"
        config.allowsInlineMediaPlayback = true
        config.mediaTypesRequiringUserActionForPlayback = []
        web = WKWebView(frame: .zero, configuration: config)
        web.navigationDelegate = self
        web.uiDelegate = self
        web.allowsBackForwardNavigationGestures = true
        web.isOpaque = false
        web.backgroundColor = view.backgroundColor
        web.scrollView.backgroundColor = view.backgroundColor
        web.scrollView.contentInsetAdjustmentBehavior = .never
        web.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(web)
        buildOffline()
        NSLayoutConstraint.activate([
            web.topAnchor.constraint(equalTo: view.safeAreaLayoutGuide.topAnchor),
            web.bottomAnchor.constraint(equalTo: view.keyboardLayoutGuide.topAnchor),
            web.leadingAnchor.constraint(equalTo: view.safeAreaLayoutGuide.leadingAnchor),
            web.trailingAnchor.constraint(equalTo: view.safeAreaLayoutGuide.trailingAnchor),
            offline.centerYAnchor.constraint(equalTo: view.centerYAnchor),
            offline.leadingAnchor.constraint(equalTo: view.leadingAnchor, constant: 32),
            offline.trailingAnchor.constraint(equalTo: view.trailingAnchor, constant: -32),
        ])
        web.load(URLRequest(url: home))
    }
    // Udo has its own light and dark themes: the edges of the screen follow the page, not the phone.
    private func matchPage() {
        web.evaluateJavaScript("(getComputedStyle(document.body).backgroundColor.match(/[\\d.]+/g) || []).map(Number)") { [weak self] value, _ in
            guard let self, let c = value as? [Double], c.count == 3 || (c.count == 4 && c[3] == 1) else { return }
            view.backgroundColor = UIColor(red: c[0] / 255, green: c[1] / 255, blue: c[2] / 255, alpha: 1)
            darkPage = 0.299 * c[0] + 0.587 * c[1] + 0.114 * c[2] < 128
            setNeedsStatusBarAppearanceUpdate()
        }
    }

    private func buildOffline() {
        let text = UILabel()
        text.text = NSLocalizedString("No connection", comment: "")
        text.font = .preferredFont(forTextStyle: .title2)
        text.adjustsFontForContentSizeCategory = true
        text.textAlignment = .center
        let again = UIButton(configuration: .filled(), primaryAction: UIAction(title: NSLocalizedString("Try again", comment: "")) { [weak self] _ in
            guard let self else { return }
            web.load(URLRequest(url: isUdo(web.url) ? web.url! : home))
        })
        again.tintColor = UIColor(red: 0.18, green: 0.48, blue: 0.23, alpha: 1)
        offline.axis = .vertical
        offline.spacing = 20
        offline.addArrangedSubview(text)
        offline.addArrangedSubview(again)
        offline.isHidden = true
        offline.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(offline)
    }

    // MARK: Notifications

    // Asked once somebody is signed in, not on the first screen.
    private func askForNotifications() {
        guard !asked else { return }
        web.callAsyncJavaScript("const r = await fetch('/api/chat/me'); return r.ok && Boolean((await r.json())?.id)", in: nil, in: .page) { [weak self] result in
            guard let self, !asked, case .success(let yes) = result, yes as? Bool == true else { return }
            asked = true
            UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound, .badge]) { allowed, _ in
                if allowed { DispatchQueue.main.async { UIApplication.shared.registerForRemoteNotifications() } }
            }
        }
    }
    func saveNotificationToken(_ token: String) {
        #if DEBUG
        let sandbox = true
        #else
        let sandbox = false
        #endif
        web.callAsyncJavaScript("await fetch('/api/chat/push/apple', { method: 'POST', headers: { 'content-type': 'application/json' }, body: JSON.stringify({ token, sandbox }) })",
                                arguments: ["token": token, "sandbox": sandbox], in: nil, in: .page, completionHandler: nil)
    }
    func openRoom(_ room: String) {
        let known = UUID(uuidString: room) != nil
        loadViewIfNeeded()
        web.load(URLRequest(url: URL(string: known ? "/chat/#room=\(room.lowercased())" : "/chat/", relativeTo: home)!))
        if known, web.url?.path.hasPrefix("/chat") == true { web.reload() } // only the part after # changed
    }

    // MARK: Pages

    func webView(_ w: WKWebView, decidePolicyFor action: WKNavigationAction, decisionHandler: @escaping (WKNavigationActionPolicy) -> Void) {
        guard let url = action.request.url else { return decisionHandler(.cancel) }
        if action.shouldPerformDownload { return decisionHandler(.download) }
        let main = action.targetFrame?.isMainFrame ?? true
        if !main || isUdo(url) || ["about", "blob"].contains(url.scheme) { return decisionHandler(.allow) }
        openOutside(url)
        decisionHandler(.cancel)
    }
    func webView(_ w: WKWebView, decidePolicyFor response: WKNavigationResponse, decisionHandler: @escaping (WKNavigationResponsePolicy) -> Void) {
        decisionHandler(response.canShowMIMEType ? .allow : .download)
    }
    func webView(_ w: WKWebView, createWebViewWith c: WKWebViewConfiguration, for action: WKNavigationAction, windowFeatures: WKWindowFeatures) -> WKWebView? {
        if let url = action.request.url { if isUdo(url) { w.load(action.request) } else { openOutside(url) } }
        return nil
    }
    private func openOutside(_ url: URL) {
        if ["https", "mailto", "tel"].contains(url.scheme?.lowercased()) { UIApplication.shared.open(url) }
    }
    func webView(_ w: WKWebView, didFinish n: WKNavigation!) {
        offline.isHidden = true
        web.isHidden = false
        matchPage()
        if w.url?.path.hasPrefix("/chat") == true { askForNotifications() }
    }
    func webView(_ w: WKWebView, didFailProvisionalNavigation n: WKNavigation!, withError error: Error) {
        let e = error as NSError
        if e.code == NSURLErrorCancelled || (e.domain == "WebKitErrorDomain" && e.code == 102) { return } // stopped on purpose, or became a download
        web.isHidden = true
        offline.isHidden = false
    }
    func webViewWebContentProcessDidTerminate(_ w: WKWebView) { w.reload() }

    // Private testing: the site asks for a tester login. iOS keeps it in the keychain.
    func webView(_ w: WKWebView, didReceive challenge: URLAuthenticationChallenge, completionHandler: @escaping (URLSession.AuthChallengeDisposition, URLCredential?) -> Void) {
        guard challenge.protectionSpace.authenticationMethod == NSURLAuthenticationMethodHTTPBasic, challenge.protectionSpace.host == home.host else {
            return completionHandler(.performDefaultHandling, nil)
        }
        if let known = challenge.proposedCredential, challenge.previousFailureCount == 0 { return completionHandler(.useCredential, known) }
        let box = UIAlertController(title: "Udo", message: "Private testing. Enter your tester login.", preferredStyle: .alert)
        box.addTextField { $0.placeholder = "User"; $0.autocapitalizationType = .none; $0.autocorrectionType = .no }
        box.addTextField { $0.placeholder = "Password"; $0.isSecureTextEntry = true }
        box.addAction(UIAlertAction(title: "Cancel", style: .cancel) { _ in completionHandler(.cancelAuthenticationChallenge, nil) })
        box.addAction(UIAlertAction(title: "OK", style: .default) { _ in
            completionHandler(.useCredential, URLCredential(user: box.textFields?[0].text ?? "", password: box.textFields?[1].text ?? "", persistence: .permanent))
        })
        present(box, animated: true)
    }

    // Camera and microphone: iOS has already asked; Udo's own pages don't need a second question.
    func webView(_ w: WKWebView, requestMediaCapturePermissionFor origin: WKSecurityOrigin, initiatedByFrame f: WKFrameInfo, type: WKMediaCaptureType, decisionHandler: @escaping (WKPermissionDecision) -> Void) {
        decisionHandler(f.isMainFrame && origin.host == home.host ? .grant : .deny)
    }

    // MARK: Questions from the page

    func webView(_ w: WKWebView, runJavaScriptAlertPanelWithMessage text: String, initiatedByFrame f: WKFrameInfo, completionHandler: @escaping () -> Void) {
        ask(text, cancel: false) { _ in completionHandler() }
    }
    func webView(_ w: WKWebView, runJavaScriptConfirmPanelWithMessage text: String, initiatedByFrame f: WKFrameInfo, completionHandler: @escaping (Bool) -> Void) {
        ask(text, cancel: true, done: completionHandler)
    }
    private func ask(_ text: String, cancel: Bool, done: @escaping (Bool) -> Void) {
        guard presentedViewController == nil else { return done(false) } // WebKit needs an answer every time
        let box = UIAlertController(title: nil, message: text, preferredStyle: .alert)
        if cancel { box.addAction(UIAlertAction(title: NSLocalizedString("Cancel", comment: ""), style: .cancel) { _ in done(false) }) }
        box.addAction(UIAlertAction(title: "OK", style: .default) { _ in done(true) })
        present(box, animated: true)
    }

    // MARK: Saving files

    func webView(_ w: WKWebView, navigationAction: WKNavigationAction, didBecome download: WKDownload) { download.delegate = self }
    func webView(_ w: WKWebView, navigationResponse: WKNavigationResponse, didBecome download: WKDownload) { download.delegate = self }
    func download(_ d: WKDownload, decideDestinationUsing response: URLResponse, suggestedFilename name: String, completionHandler: @escaping (URL?) -> Void) {
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        try? FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        let file = folder.appendingPathComponent((name as NSString).lastPathComponent)
        saved[ObjectIdentifier(d)] = file
        completionHandler(file)
    }
    func downloadDidFinish(_ d: WKDownload) {
        guard let file = saved.removeValue(forKey: ObjectIdentifier(d)), presentedViewController == nil else { return }
        let share = UIActivityViewController(activityItems: [file], applicationActivities: nil)
        share.popoverPresentationController?.sourceView = view
        share.popoverPresentationController?.sourceRect = CGRect(x: view.bounds.midX, y: view.bounds.midY, width: 1, height: 1)
        share.completionWithItemsHandler = { _, _, _, _ in try? FileManager.default.removeItem(at: file.deletingLastPathComponent()) }
        present(share, animated: true)
    }
    func download(_ d: WKDownload, didFailWithError error: Error, resumeData: Data?) { saved.removeValue(forKey: ObjectIdentifier(d)) }
}
