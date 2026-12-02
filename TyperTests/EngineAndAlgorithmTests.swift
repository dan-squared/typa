import Foundation
import Testing
@testable import Typer

struct EngineAndAlgorithmTests {
    @Test
    func persistedAppSettingsDecodesPartialLegacyPayloadWithoutWiping() throws {
        // Minimal JSON from an older app version missing newer keys
        let legacyJSON = #"{"timeLimit":45,"dailyGoalMinutes":20,"fontSize":34}"#
        let data = try #require(legacyJSON.data(using: .utf8))
        let decoded = try JSONDecoder().decode(PersistedAppSettings.self, from: data)

        #expect(decoded.timeLimit == 45)
        #expect(decoded.dailyGoalMinutes == 20)
        #expect(decoded.fontSize == 34)
        #expect(decoded.adaptiveTargetWPM == AppSettings.default.adaptiveTargetWPM)
        #expect(decoded.keySoundPackRaw == AppSettings.default.keySoundPack.rawValue)
    }

    @Test
    func adaptiveSessionRecorderRetainsCorrectionsAndRejectedMissesOnTruncate() {
        var recorder = AdaptiveSessionRecorder()
        let t0 = Date()
        recorder.recordAccepted(expected: "a", typed: "s", at: t0, cursorIndex: 0)
        recorder.recordRejected(expected: "a", at: t0.addingTimeInterval(0.05), cursorIndex: 0)
        recorder.recordCorrection(expected: "a", previousExpected: nil, at: t0.addingTimeInterval(0.10), cursorIndex: 0)
        recorder.truncate(to: 0)
        recorder.recordAccepted(expected: "a", typed: "a", at: t0.addingTimeInterval(0.20), cursorIndex: 0)

        let lesson = AdaptiveLessonState(
            activeAlphabet: ["a"],
            focusedKey: "a",
            forcedKeys: [],
            targetWPM: 60,
            source: "test"
        )
        let payload = recorder.makePayload(lesson: lesson)
        let statA = payload.keyStats.first(where: { $0.key == "a" })

        #expect(statA?.hitCount == 1)
        #expect(statA?.missCount == 1)
        #expect(payload.telemetry?.steps.contains(where: { $0.kind == .corrected }) == true)
    }

    @Test
    @MainActor
    func keyboardSnapshotSeparatesHandsForSameFingerRatioAndClampsIntensity() {
        // "a" (left pinky) -> "p" (right pinky) should NOT count as same-finger!
        let payload = AdaptiveSessionPayload(
            lesson: AdaptiveLessonState(
                activeAlphabet: ["a", "p"],
                focusedKey: "a",
                forcedKeys: [],
                targetWPM: 60,
                source: "test"
            ),
            keyStats: [
                AdaptiveSessionKeyStat(key: "a", hitCount: 100, missCount: 80, timeToTypeMS: 200)
            ],
            transitions: [
                AdaptiveSessionTransitionStat(fromKey: "a", toKey: "p", count: 4, averageTimeMS: 100)
            ]
        )
        let result = AdaptiveHistoryResult(
            date: Date(),
            wpm: 60,
            accuracy: 100,
            adaptivePayload: payload,
            contributesToAdaptiveProfile: true
        )

        let derived = AdaptiveTypingEngine.makeDerivedSnapshot(
            results: [result],
            language: .english,
            settings: .default
        )
        let snapshot = derived.analysis.keyboard
        #expect(snapshot.sameHandRatio == 0)
        #expect(snapshot.sameFingerRatio == 0)
        #expect((snapshot.keyIntensity["a"] ?? -1) <= 1.0)
        #expect((snapshot.keyIntensity["a"] ?? -1) >= 0.0)
    }

    @Test
    func historyTransferDeduplicationIDIsFixedLengthSHA256() {
        let key = HistoryTransferDeduplicationKey(
            timestampMS: 1_700_000_000_000,
            mode: "learning",
            durationMS: 15_000,
            words: 30,
            wpmHundredths: 6000,
            accuracyHundredths: 9800,
            rawInput: "hello world",
            errors: 1,
            adaptivePayloadJSON: nil
        )
        #expect(key.stableID.count == 64)
        #expect(key.stableID == key.stableID)
    }
}
