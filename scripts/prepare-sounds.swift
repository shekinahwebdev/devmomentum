import Foundation

let root = CommandLine.arguments.dropFirst().first.map(URL.init(fileURLWithPath:)) ?? URL(fileURLWithPath: FileManager.default.currentDirectoryPath)
do {
        let output = root.appendingPathComponent("Resources/Sounds", isDirectory: true)
        try? FileManager.default.createDirectory(at: output, withIntermediateDirectories: true)
        let tones: [(String, Double, Double, Double)] = [
            ("focus-start.caf", 660, 0.16, 0.22),
            ("focus-complete.caf", 520, 0.18, 0.35),
            ("reminder.caf", 440, 0.14, 0.28),
            ("learning.caf", 580, 0.14, 0.25),
            ("achievement.caf", 740, 0.16, 0.4),
            ("milestone.caf", 620, 0.18, 0.32),
            ("weekly-review.caf", 500, 0.2, 0.45)
        ]
    for (name, frequency, attack, duration) in tones {
        let wavURL = output.appendingPathComponent((name as NSString).deletingPathExtension).appendingPathExtension("wav")
        try writeTone(url: wavURL, frequency: frequency, attack: attack, duration: duration)
    }
} catch {
    fputs("prepare-sounds failed\n", stderr)
    exit(1)
}

func writeTone(url: URL, frequency: Double, attack: Double, duration: Double) throws {
        let sampleRate = 44_100.0
        let frameCount = Int(sampleRate * duration)
        var samples = [Int16]()
        samples.reserveCapacity(frameCount)
        for frame in 0..<frameCount {
            let t = Double(frame) / sampleRate
            let envelope: Double
            if t < attack {
                envelope = t / attack
            } else {
                envelope = max(0, 1 - ((t - attack) / max(0.001, duration - attack)))
            }
            let sample = sin(2 * Double.pi * frequency * t) * envelope * 0.35
            samples.append(Int16(max(-1, min(1, sample)) * 32_000))
        }
        let wav = makeWAV(samples: samples, sampleRate: Int(sampleRate))
        try wav.write(to: url)
}

func makeWAV(samples: [Int16], sampleRate: Int) -> Data {
        var data = Data()
        data.reserveCapacity(44 + samples.count * 2)
        data.append(contentsOf: "RIFF".utf8)
        let chunkSize = UInt32(36 + samples.count * 2)
        data.append(contentsOf: withUnsafeBytes(of: chunkSize.littleEndian, Array.init))
        data.append(contentsOf: "WAVE".utf8)
        data.append(contentsOf: "fmt ".utf8)
        data.append(contentsOf: withUnsafeBytes(of: UInt32(16).littleEndian, Array.init))
        data.append(contentsOf: withUnsafeBytes(of: UInt16(1).littleEndian, Array.init))
        data.append(contentsOf: withUnsafeBytes(of: UInt16(1).littleEndian, Array.init))
        data.append(contentsOf: withUnsafeBytes(of: UInt32(sampleRate).littleEndian, Array.init))
        let byteRate = UInt32(sampleRate * 2)
        data.append(contentsOf: withUnsafeBytes(of: byteRate.littleEndian, Array.init))
        data.append(contentsOf: withUnsafeBytes(of: UInt16(2).littleEndian, Array.init))
        data.append(contentsOf: withUnsafeBytes(of: UInt16(16).littleEndian, Array.init))
        data.append(contentsOf: "data".utf8)
        data.append(contentsOf: withUnsafeBytes(of: UInt32(samples.count * 2).littleEndian, Array.init))
        for sample in samples {
            data.append(contentsOf: withUnsafeBytes(of: sample.littleEndian, Array.init))
        }
        return data
}