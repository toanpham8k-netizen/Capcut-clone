import AVFoundation
import Flutter
import UIKit

/// iOS Native Media Engine bridge (AVFoundation + CoreImage/Metal ready).
/// Register inside AppDelegate.swift when building on macOS/Xcode.
public class MediaEnginePlugin: NSObject, FlutterPlugin {
    private var player: AVPlayer?
    private var exportSession: AVAssetExportSession?

    public static func register(with registrar: FlutterPluginRegistrar) {
        let channel = FlutterMethodChannel(
            name: "com.capcutmvp.app/media_engine",
            binaryMessenger: registrar.messenger()
        )
        let instance = MediaEnginePlugin()
        registrar.addMethodCallDelegate(instance, channel: channel)
    }

    public func handle(_ call: FlutterMethodCall, result: @escaping FlutterResult) {
        switch call.method {
        case "probeMedia":
            guard let args = call.arguments as? [String: Any],
                  let path = args["path"] as? String else {
                result(["durationMs": 3000, "width": 1080, "height": 1920])
                return
            }
            let asset = AVURLAsset(url: URL(fileURLWithPath: path))
            let durationMs = Int(CMTimeGetSeconds(asset.duration) * 1000.0)
            let track = asset.tracks(withMediaType: .video).first
            let size = track?.naturalSize ?? CGSize(width: 1080, height: 1920)
            result([
                "durationMs": max(durationMs, 1000),
                "width": Int(abs(size.width)),
                "height": Int(abs(size.height))
            ])
        case "play":
            player?.play()
            result(nil)
        case "pause":
            player?.pause()
            result(nil)
        case "releasePreview":
            player?.pause()
            player = nil
            result(nil)
        default:
            result(FlutterMethodNotImplemented)
        }
    }
}
