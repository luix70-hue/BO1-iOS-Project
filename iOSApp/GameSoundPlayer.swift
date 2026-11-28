import AVFoundation
import Foundation

/// Small original synthesized effects; no external audio assets required.
@MainActor
final class GameSoundPlayer {
    enum Effect {
        case shot, hit, enemySpawn, roundUp, gameOver
    }

    private var player: AVAudioPlayer?

    func play(_ effect: Effect) {
        let resourceName: String
        switch effect {
        case .shot: resourceName = "shot"
        case .hit: resourceName = "hit"
        case .enemySpawn: resourceName = "enemy_spawn"
        case .roundUp: resourceName = "round_up"
        case .gameOver: resourceName = "game_over"
        }
        if let url = ExternalGameFolderManager.shared.urlForSound("\(resourceName).wav")
            ?? Bundle.main.url(forResource: resourceName, withExtension: "wav"),
           let externalPlayer = try? AVAudioPlayer(contentsOf: url) {
            player = externalPlayer
            player?.prepareToPlay()
            player?.play()
            return
        }

        let settings: (start: Double, end: Double, duration: Double, volume: Double)
        switch effect {
        case .shot: settings = (880, 210, 0.075, 0.18)
        case .hit: settings = (145, 65, 0.16, 0.28)
        case .enemySpawn: settings = (190, 95, 0.22, 0.16)
        case .roundUp: settings = (440, 880, 0.34, 0.22)
        case .gameOver: settings = (330, 70, 0.65, 0.24)
        }

        do {
            let data = makeWave(start: settings.start, end: settings.end,
                                duration: settings.duration, volume: settings.volume)
            player = try AVAudioPlayer(data: data)
            player?.prepareToPlay()
            player?.play()
        } catch {
            // Gameplay continues if audio playback is unavailable.
        }
    }

    private func makeWave(start: Double, end: Double,
                          duration: Double, volume: Double) -> Data {
        let sampleRate = 22_050.0
        let count = Int(sampleRate * duration)
        var samples = Data()
        samples.reserveCapacity(count * 2)

        for index in 0..<count {
            let progress = Double(index) / Double(max(1, count - 1))
            let frequency = start + (end - start) * progress
            let time = Double(index) / sampleRate
            let envelope = min(1, Double(index) / 180) * pow(1 - progress, 1.25)
            let sample = Int16(max(-1, min(1, sin(2 * Double.pi * frequency * time) * envelope * volume)) * 32_767)
            var littleEndian = sample.littleEndian
            withUnsafeBytes(of: &littleEndian) { samples.append(contentsOf: $0) }
        }

        var wav = Data()
        func append<T: FixedWidthInteger>(_ value: T) {
            var little = value.littleEndian
            withUnsafeBytes(of: &little) { wav.append(contentsOf: $0) }
        }
        wav.append(contentsOf: Array("RIFF".utf8))
        append(UInt32(36 + samples.count))
        wav.append(contentsOf: Array("WAVE".utf8))
        wav.append(contentsOf: Array("fmt ".utf8))
        append(UInt32(16))
        append(UInt16(1))
        append(UInt16(1))
        append(UInt32(Int(sampleRate)))
        append(UInt32(Int(sampleRate) * 2))
        append(UInt16(2))
        append(UInt16(16))
        wav.append(contentsOf: Array("data".utf8))
        append(UInt32(samples.count))
        wav.append(samples)
        return wav
    }
}
