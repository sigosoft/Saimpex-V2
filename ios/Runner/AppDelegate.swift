import CallKit
import Flutter
import GoogleMaps
import PushKit
import UIKit
import flutter_callkit_incoming

@main
@objc class AppDelegate: FlutterAppDelegate, FlutterImplicitEngineDelegate, PKPushRegistryDelegate {
  private var voipRegistry: PKPushRegistry?

  /// Used only if a VoIP push arrives before the Flutter plugins are ready:
  /// iOS requires every VoIP push to be reported to CallKit.
  private lazy var fallbackProvider: CXProvider = {
    let config = CXProviderConfiguration()
    config.supportsVideo = false
    config.maximumCallGroups = 1
    config.maximumCallsPerCallGroup = 1
    return CXProvider(configuration: config)
  }()

  override func application(
    _ application: UIApplication,
    didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?
  ) -> Bool {
    GMSServices.provideAPIKey("AIzaSyDSJYUxyO9KZHUpbDuvr-W1LxElSxjAWuw")
    let launched = super.application(application, didFinishLaunchingWithOptions: launchOptions)
    // In-app calls: PushKit wakes the app for an incoming call even when it
    // was closed. The token goes to the server via Dart (calls/voipToken).
    let registry = PKPushRegistry(queue: DispatchQueue.main)
    registry.delegate = self
    registry.desiredPushTypes = [.voIP]
    voipRegistry = registry
    return launched
  }

  func didInitializeImplicitFlutterEngine(_ engineBridge: FlutterImplicitEngineBridge) {
    GeneratedPluginRegistrant.register(with: engineBridge.pluginRegistry)
  }

  // MARK: PushKit

  func pushRegistry(_ registry: PKPushRegistry, didUpdate credentials: PKPushCredentials, for type: PKPushType) {
    let token = credentials.token.map { String(format: "%02x", $0) }.joined()
    SwiftFlutterCallkitIncomingPlugin.sharedInstance?.setDevicePushTokenVoIP(token)
  }

  func pushRegistry(_ registry: PKPushRegistry, didInvalidatePushTokenFor type: PKPushType) {
    SwiftFlutterCallkitIncomingPlugin.sharedInstance?.setDevicePushTokenVoIP("")
  }

  /// Backend CallPushService sends: type, call_id, uuid, order_id, order_code,
  /// caller_role, caller_name, caller_image, ring_timeout. No phone number.
  func pushRegistry(
    _ registry: PKPushRegistry,
    didReceiveIncomingPushWith payload: PKPushPayload,
    for type: PKPushType,
    completion: @escaping () -> Void
  ) {
    guard type == .voIP else {
      completion()
      return
    }
    let p = payload.dictionaryPayload
    let uuid = (p["uuid"] as? String) ?? UUID().uuidString
    let name = (p["caller_name"] as? String) ?? ""
    let orderCode = (p["order_code"] as? String) ?? ""
    let ring = Int((p["ring_timeout"] as? String) ?? "") ?? 30

    guard let plugin = SwiftFlutterCallkitIncomingPlugin.sharedInstance else {
      reportAndDrop(uuid: uuid, name: name, completion: completion)
      return
    }

    let data = flutter_callkit_incoming.Data(
      id: uuid,
      nameCaller: name.isEmpty ? "SAIMPEX" : name,
      handle: orderCode,
      type: 0
    )
    data.appName = "SAIMPEX"
    data.duration = ring * 1000
    data.handleType = "generic"
    data.supportsVideo = false
    data.maximumCallGroups = 1
    data.maximumCallsPerCallGroup = 1
    data.supportsDTMF = false
    data.supportsHolding = false
    data.supportsGrouping = false
    data.supportsUngrouping = false
    data.includesCallsInRecents = false
    data.configureAudioSession = true
    data.audioSessionMode = "voiceChat"
    data.audioSessionActive = true
    data.ringtonePath = "system_ringtone_default"
    data.extra = [
      "call_id": (p["call_id"] as? String) ?? "",
      "order_id": (p["order_id"] as? String) ?? "",
      "order_code": orderCode,
      "caller_image": (p["caller_image"] as? String) ?? "",
    ]
    plugin.showCallkitIncoming(data, fromPushKit: true) {
      completion()
    }
  }

  /// Plugins not loaded yet: report the call (required by iOS) and end it at
  /// once; the server marks it missed and the caller sees "No answer".
  private func reportAndDrop(uuid: String, name: String, completion: @escaping () -> Void) {
    let id = UUID(uuidString: uuid) ?? UUID()
    let update = CXCallUpdate()
    update.localizedCallerName = name.isEmpty ? "SAIMPEX" : name
    update.hasVideo = false
    fallbackProvider.reportNewIncomingCall(with: id, update: update) { _ in
      self.fallbackProvider.reportCall(with: id, endedAt: Date(), reason: .failed)
      completion()
    }
  }
}
