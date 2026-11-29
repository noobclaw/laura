import Flutter
import UIKit
import GameKit

@main
@objc class AppDelegate: FlutterAppDelegate, FlutterImplicitEngineDelegate {
  private var gameCenterChannel: FlutterMethodChannel?
  private var gameCenter: CozyGameCenter?
  override func application(
    _ application: UIApplication,
    didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?
  ) -> Bool {
    return super.application(application, didFinishLaunchingWithOptions: launchOptions)
  }

  func didInitializeImplicitFlutterEngine(_ engineBridge: FlutterImplicitEngineBridge) {
    GeneratedPluginRegistrant.register(with: engineBridge.pluginRegistry)
    let coordinator = CozyGameCenter()
    gameCenter = coordinator
    let channel = FlutterMethodChannel(name: "com.laura.cozydays/game-center", binaryMessenger: engineBridge.applicationRegistrar.messenger())
    gameCenterChannel = channel
    channel.setMethodCallHandler { [weak coordinator] call, result in
      guard call.method == "open" else { result(FlutterMethodNotImplemented); return }
      guard let score = (call.arguments as? [String: Any])?["score"] as? Int, (0...480).contains(score) else {
        result(FlutterError(code: "invalidScore", message: nil, details: nil)); return
      }
      DispatchQueue.main.async { coordinator?.open(score: score, result: result) }
    }
  }
}

// GameKit owns authentication and the leaderboard UI; no Game Center identity is copied into web saves.
private final class CozyGameCenter: NSObject, GKGameCenterControllerDelegate {
  private let board = "com.laura.cozydays.totalstars"
  private var pending: FlutterResult?
  private var score = 0
  private var authenticating = false
  private var requestID = UUID()

  private func presenter() -> UIViewController? {
    var controller = UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }
      .flatMap { $0.windows }.first { $0.isKeyWindow }?.rootViewController
    while let presented = controller?.presentedViewController { controller = presented }
    return controller
  }
  func open(score: Int, result: @escaping FlutterResult) {
    guard pending == nil else { result(FlutterError(code: "busy", message: nil, details: nil)); return }
    pending = result; self.score = score
    let request = UUID(); requestID = request
    DispatchQueue.main.asyncAfter(deadline: .now() + 80) { [weak self] in
      guard let self, self.requestID == request, self.pending != nil else { return }
      self.finish("timeout")
    }
    if GKLocalPlayer.local.isAuthenticated { submitAndShow(); return }
    authenticating = true
    GKLocalPlayer.local.authenticateHandler = { [weak self] controller, _ in
      DispatchQueue.main.async {
        guard let self, self.requestID == request, self.authenticating, self.pending != nil else { return }
        if let controller {
          guard let presenter = self.presenter() else { self.finish("unavailable"); return }
          presenter.present(controller, animated: true)
        } else if GKLocalPlayer.local.isAuthenticated {
          self.authenticating = false; self.submitAndShow()
        } else { self.finish("notAuthenticated") }
      }
    }
  }
  private func submitAndShow() {
    let request = requestID
    GKLeaderboard.submitScore(score, context: 0, player: GKLocalPlayer.local, leaderboardIDs: [board]) { [weak self] error in
      DispatchQueue.main.async {
        guard let self, self.requestID == request, self.pending != nil else { return }
        guard error == nil else { self.finish("unavailable"); return }
        guard let presenter = self.presenter() else { self.finish("unavailable"); return }
        let controller = GKGameCenterViewController(leaderboardID: self.board, playerScope: .global, timeScope: .allTime)
        controller.gameCenterDelegate = self
        presenter.present(controller, animated: true) { self.finish(nil) }
      }
    }
  }
  private func finish(_ code: String?) {
    let callback = pending; pending = nil; authenticating = false
    if let code { callback?(FlutterError(code: code, message: nil, details: nil)) }
    else { callback?(nil) }
  }
  func gameCenterViewControllerDidFinish(_ gameCenterViewController: GKGameCenterViewController) {
    gameCenterViewController.dismiss(animated: true)
  }
}
