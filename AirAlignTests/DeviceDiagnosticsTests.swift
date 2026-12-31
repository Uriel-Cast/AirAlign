import Foundation
import Testing
@testable import AirAlign

struct DeviceDiagnosticsTests {
    private let date = Date(timeIntervalSince1970: 0)

    private func receive(
        _ log: inout DiagnosticsLog, at time: TimeInterval, arrival: TimeInterval? = nil, pitch: Double = 0
    ) {
        log.record(.sample(MotionSample(timestamp: time, pitch: pitch)), arrival: arrival ?? time, date: date)
    }

    @Test func countsLiveSamplesAndTheLongestGapAway() throws {
        var log = DiagnosticsLog()
        log.enterBackground(at: 100, date: date)
        for time in [101.0, 102, 110, 111] { receive(&log, at: time) }
        log.leaveBackground(at: 130, date: date)

        let period = try #require(log.periods.first)
        #expect(period.liveSamples == 4)
        #expect(period.lateSamples == 0)
        #expect(period.longestGap(at: 500) == 19)
        #expect(period.length(at: 500) == 30)
    }

    @Test func samplesDeliveredOnReturnDoNotFillTheGap() throws {
        var log = DiagnosticsLog()
        log.enterBackground(at: 100, date: date)
        receive(&log, at: 110, arrival: 160)
        log.leaveBackground(at: 160, date: date)
        receive(&log, at: 159.5, arrival: 160.1)

        let period = try #require(log.periods.first)
        #expect(period.liveSamples == 0)
        #expect(period.lateSamples == 2)
        #expect(period.longestGap(at: 500) == 60)
    }

    @Test func foregroundSamplesBelongToNoPeriod() {
        var log = DiagnosticsLog()
        receive(&log, at: 1)
        log.enterBackground(at: 10, date: date)
        log.leaveBackground(at: 20, date: date)
        receive(&log, at: 21)

        #expect(log.sampleCount == 2)
        #expect(log.periods.first?.liveSamples == 0)
        #expect(!log.isInBackground)
    }

    @Test func pitchChangeIsMeasuredFromZero() {
        var log = DiagnosticsLog()
        #expect(log.pitchChange == nil)
        receive(&log, at: 1, pitch: 4)
        log.markZero()
        receive(&log, at: 2, pitch: -17)

        #expect(log.pitchChange == -21)
        #expect(log.rate(at: 2) == 1)
        #expect(log.rate(at: 60) == 0)
    }

    @Test func disconnectionClearsTheReading() {
        var log = DiagnosticsLog()
        receive(&log, at: 1)
        log.record(.disconnected, arrival: 2, date: date)

        #expect(log.latest == nil)
        #expect(log.entries.first?.kind == .disconnected)
    }

    @Test func logIsBounded() {
        var log = DiagnosticsLog()
        for index in 0..<200 {
            log.record(.walking(index.isMultiple(of: 2)), arrival: Double(index), date: date)
        }

        #expect(log.entries.count == DiagnosticsLog.maximumEntries)
    }

    @Test func reportReadsAsText() {
        let defaults = UserDefaults(suiteName: "DeviceDiagnosticsTests.\(UUID().uuidString)")!
        let language = LanguageStore(defaults: defaults)
        language.language = .en
        var log = DiagnosticsLog()
        log.enterBackground(at: 10, date: date)
        receive(&log, at: 11, pitch: -3)
        log.leaveBackground(at: 20, date: date)

        let text = DiagnosticsReport(language: language).text(
            status: .init(isSupported: true, authorization: .authorized, deviceName: nil, isRunning: true),
            log: log, now: 30, date: date
        )

        #expect(text.contains("Headphones: None connected"))
        #expect(text.contains("Pitch: -3.0°"))
        #expect(text.contains("Longest gap: 9.00 s"))
        #expect(text.contains("App came back"))
    }
}
