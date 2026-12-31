// The alert sounds, generated in code. Mono floating point samples in -1...1.

import Foundation

nonisolated enum ToneSynthesizer {
    static let sampleRate = 44_100.0
    static let peak: Float = 0.8
    /// Every tone fades to silence over this time, to avoid a click at its end.
    private static let release = 0.005

    private struct Partial {
        var frequency: Double
        var amplitude: Double
        /// Time constant of the exponential decay, seconds.
        var decay: Double
    }

    static func duration(of sound: AlertSound) -> TimeInterval {
        switch sound {
        case .drop: 0.18
        case .wood: 0.09
        case .bell: 0.7
        }
    }

    /// Length of a rhythm played with a sound, from the first tap to the last tail.
    static func duration(of sound: AlertSound, rhythm: AlertRhythm) -> TimeInterval {
        (rhythm.offsets.last ?? 0) + duration(of: sound)
    }

    static func tone(_ sound: AlertSound, sampleRate: Double = sampleRate) -> [Float] {
        switch sound {
        case .drop:
            // A pitch that glides up quickly, like a drop of water.
            shape(sound, attack: 0.004, sampleRate: sampleRate) { time in
                let start = 520.0, end = 1250.0, glide = 0.025
                let cycles = end * time - (end - start) * glide * (1 - exp(-time / glide))
                return sin(2 * .pi * cycles) * exp(-time / 0.045)
            }
        case .wood:
            partials(sound, attack: 0.001, sampleRate: sampleRate, [
                Partial(frequency: 820, amplitude: 1, decay: 0.018),
                Partial(frequency: 2140, amplitude: 0.5, decay: 0.009),
            ])
        case .bell:
            partials(sound, attack: 0.003, sampleRate: sampleRate, [
                Partial(frequency: 880, amplitude: 1, decay: 0.22),
                Partial(frequency: 2429, amplitude: 0.5, decay: 0.13),
                Partial(frequency: 4752, amplitude: 0.25, decay: 0.07),
            ])
        }
    }

    /// One buffer with a tone at every tap, so the rhythm is exact to the sample.
    static func render(_ sound: AlertSound, rhythm: AlertRhythm, sampleRate: Double = sampleRate) -> [Float] {
        let tone = tone(sound, sampleRate: sampleRate)
        let starts = rhythm.offsets.map { Int(($0 * sampleRate).rounded()) }
        var buffer = [Float](repeating: 0, count: (starts.last ?? 0) + tone.count)
        for start in starts {
            for (index, value) in tone.enumerated() {
                buffer[start + index] += value
            }
        }
        // Overlapping tails can add up past full scale.
        return limited(buffer)
    }

    /// A 16 bit mono PCM WAV file.
    static func wav(_ samples: [Float], sampleRate: Double = sampleRate) -> Data {
        let dataSize = UInt32(samples.count * 2)
        let rate = UInt32(sampleRate)
        var data = Data(capacity: 44 + samples.count * 2)

        func append(_ text: String) { data.append(contentsOf: text.utf8) }
        func append<Value: FixedWidthInteger>(_ value: Value) {
            withUnsafeBytes(of: value.littleEndian) { data.append(contentsOf: $0) }
        }

        append("RIFF")
        append(36 + dataSize)
        append("WAVE")
        append("fmt ")
        append(UInt32(16))
        append(UInt16(1))  // PCM
        append(UInt16(1))  // channels
        append(rate)
        append(rate * 2)  // bytes per second
        append(UInt16(2))  // bytes per frame
        append(UInt16(16))  // bits per sample
        append("data")
        append(dataSize)
        for sample in samples {
            append(Int16((max(-1, min(1, sample)) * Float(Int16.max)).rounded()))
        }
        return data
    }

    private static func partials(
        _ sound: AlertSound, attack: Double, sampleRate: Double, _ partials: [Partial]
    ) -> [Float] {
        shape(sound, attack: attack, sampleRate: sampleRate) { time in
            partials.reduce(0) { sum, partial in
                sum + partial.amplitude * sin(2 * .pi * partial.frequency * time) * exp(-time / partial.decay)
            }
        }
    }

    /// Samples `wave`, applies attack and release, and scales to `peak`.
    private static func shape(
        _ sound: AlertSound, attack: Double, sampleRate: Double, wave: (Double) -> Double
    ) -> [Float] {
        let length = duration(of: sound)
        let count = Int((length * sampleRate).rounded())
        let samples = (0..<count).map { index in
            let time = Double(index) / sampleRate
            let fadeIn = min(1, time / attack)
            let fadeOut = max(0, min(1, (Double(count - 1 - index) / sampleRate) / release))
            return Float(wave(time) * fadeIn * fadeOut)
        }
        let loudest = samples.map(abs).max() ?? 0
        return loudest > 0 ? samples.map { $0 * (peak / loudest) } : samples
    }

    private static func limited(_ samples: [Float]) -> [Float] {
        let loudest = samples.map(abs).max() ?? 0
        return loudest > 1 ? samples.map { $0 / loudest } : samples
    }
}
