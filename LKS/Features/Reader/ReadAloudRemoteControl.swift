import AVFoundation
import MediaPlayer
import UIKit

enum ReadAloudRemoteControlInstaller {
    private static let installed = ReadAloudRemoteControl()

    static func install(controller: @escaping () -> ReadAloudController?) {
        installed.configure(controller: controller)
    }
}

private final class ReadAloudRemoteControl: @unchecked Sendable {
    private var controllerProvider: (() -> ReadAloudController?)?
    private var notifications: [NSObjectProtocol] = []

    func configure(controller: @escaping () -> ReadAloudController?) {
        guard notifications.isEmpty else {
            controllerProvider = controller
            return
        }
        controllerProvider = controller
        let center = MPRemoteCommandCenter.shared()
        center.playCommand.addTarget { [weak self] _ in
            Task { @MainActor in
                self?.controllerProvider?()?.play()
            }
            return .success
        }
        center.pauseCommand.addTarget { [weak self] _ in
            Task { @MainActor in
                self?.controllerProvider?()?.pause()
            }
            return .success
        }
        center.togglePlayPauseCommand.addTarget { [weak self] _ in
            Task { @MainActor in
                guard let controller = self?.controllerProvider?() else { return }
                if controller.snapshot.state == .playing {
                    controller.pause()
                } else {
                    controller.play()
                }
            }
            return .success
        }
        center.previousTrackCommand.addTarget { [weak self] _ in
            Task { @MainActor in
                self?.controllerProvider?()?.previousSentence()
            }
            return .success
        }
        center.nextTrackCommand.addTarget { [weak self] _ in
            Task { @MainActor in
                self?.controllerProvider?()?.nextSentence()
            }
            return .success
        }

        let notificationCenter = NotificationCenter.default
        notifications.append(
            notificationCenter.addObserver(
                forName: AVAudioSession.interruptionNotification,
                object: nil,
                queue: .main
            ) { [weak self] notification in
                let type = notification.userInfo?[AVAudioSessionInterruptionTypeKey] as? UInt
                if type == AVAudioSession.InterruptionType.began.rawValue {
                    Task { @MainActor in
                        self?.controllerProvider?()?.handleInterruption()
                    }
                }
            }
        )
        notifications.append(
            notificationCenter.addObserver(
                forName: AVAudioSession.routeChangeNotification,
                object: nil,
                queue: .main
            ) { [weak self] notification in
                guard let reason = notification.userInfo?[AVAudioSessionRouteChangeReasonKey] as? UInt,
                      reason == AVAudioSession.RouteChangeReason.oldDeviceUnavailable.rawValue
                else {
                    return
                }
                Task { @MainActor in
                    self?.controllerProvider?()?.handleRouteChange()
                }
            }
        )
    }
}
