import Foundation
import Testing
@testable import Typer

struct AdaptiveEngineV2Tests {
    @Test
    @MainActor
    func trimmedMedianResistsSingleOutlierPause() {
        var recorder = AdaptiveSessionRecorder()
        let base = Date(timeIntervalSince1970: 1_700_000_000)
        // Type "aaaaa": 6 intervals of ~80ms, plus 1 outlier pause of 1,900ms.
        let intervals: [TimeInterval] = [0.08, 0.08, 0.08, 0.08, 0.08, 1.90]
        var cursor = base
        recorder.recordAccepted(expected: "a", typed: "a", at: cursor, cursorIndex: 0)
        for (idx, dt) in intervals.enumerated() {
            cursor = cursor.addingTimeInterval(dt)
            recorder.recordAccepted(expected: "a", typed: "a", at: cursor, cursorIndex: idx + 1)
        }

        let payload = recorder.makePayload(lesson: .empty)
        let statA = payload.keyStats.first(where: { $0.key == "a" })
        // Raw mean would be (400 + 1900) / 6 = 383ms; 20%-trimmed mean drops both tails -> ~80ms.
        #expect((statA?.timeToTypeMS ?? 999) < 100)
    }

    @Test
    @MainActor
    func decayedBetaBinomialRecoversFromEarlyMistakes() {
        var settings = AppSettings.default
        settings.adaptiveTargetWPM = 35 // targetMS = 342.8ms

        var results: [AdaptiveHistoryResult] = []
        let start = Date(timeIntervalSince1970: 1_700_000_000)

        // Session 0: rough start on "e" (10 hits, 20 misses -> 33% raw accuracy).
        results.append(
            makeResult(
                date: start,
                keyStats: [AdaptiveSessionKeyStat(key: "e", hitCount: 10, missCount: 20, timeToTypeMS: 250)]
            )
        )

        // 15 clean sessions on "e" (15 hits, 0 misses each).
        for day in 1...15 {
            results.append(
                makeResult(
                    date: start.addingTimeInterval(Double(day) * 3_600),
                    keyStats: [AdaptiveSessionKeyStat(key: "e", hitCount: 15, missCount: 0, timeToTypeMS: 220)]
                )
            )
        }

        let snapshot = AdaptiveTypingEngine.makeDerivedSnapshot(
            results: results,
            language: .english,
            settings: settings
        )
        let profileE = snapshot.analysis.allKeys.first(where: { $0.key == "e" })
        #expect((profileE?.accuracy ?? 0) >= 0.94)
    }

    @Test
    @MainActor
    func fsrsRetrievabilityFlagsReviewAfterFourteenDayGap() {
        var settings = AppSettings.default
        settings.adaptiveTargetWPM = 35

        let start = Date(timeIntervalSince1970: 1_700_000_000)
        // Practice "e" once, then "t" 14 days later so referenceDate is 14 days after "e".
        let results = [
            makeResult(
                date: start,
                keyStats: [AdaptiveSessionKeyStat(key: "e", hitCount: 20, missCount: 0, timeToTypeMS: 220)]
            ),
            makeResult(
                date: start.addingTimeInterval(14 * 86_400),
                keyStats: [AdaptiveSessionKeyStat(key: "t", hitCount: 20, missCount: 0, timeToTypeMS: 220)]
            )
        ]

        let snapshot = AdaptiveTypingEngine.makeDerivedSnapshot(
            results: results,
            language: .english,
            settings: settings
        )
        let profileE = snapshot.analysis.allKeys.first(where: { $0.key == "e" })
        #expect(profileE?.isDueForReview == true)
        #expect((profileE?.retrievability ?? 1.0) < 0.88)
        #expect(snapshot.lessonGenerationContext.reviewKeys.contains("e"))
    }

    @Test
    @MainActor
    func biomechanicalNormalizationAndTelemetryElevateTrueBottlenecks() {
        var settings = AppSettings.default
        settings.adaptiveTargetWPM = 50 // targetMS = 240ms
        let now = Date(timeIntervalSince1970: 1_700_000_000)

        // Both "e->d" (same-finger, 1.42x ergonomic baseline = 340.8ms) and "t->h" (alternating-hand, 1.0x = 240ms)
        // are typed at 310ms. "t->h" is genuinely slow; "e->d" is within ergonomic baseline.
        // Plus "i->n" has missedDigraphs telemetry.
        let payload = AdaptiveSessionPayload(
            lesson: AdaptiveLessonState(
                activeAlphabet: ["e", "t", "a", "o", "i", "n", "d", "h"],
                focusedKey: nil,
                forcedKeys: [],
                targetWPM: 50,
                source: "adaptive"
            ),
            keyStats: [
                AdaptiveSessionKeyStat(key: "e", hitCount: 30, missCount: 0, timeToTypeMS: 200),
                AdaptiveSessionKeyStat(key: "t", hitCount: 30, missCount: 0, timeToTypeMS: 200),
                AdaptiveSessionKeyStat(key: "a", hitCount: 30, missCount: 0, timeToTypeMS: 200),
                AdaptiveSessionKeyStat(key: "o", hitCount: 30, missCount: 0, timeToTypeMS: 200),
                AdaptiveSessionKeyStat(key: "i", hitCount: 30, missCount: 0, timeToTypeMS: 200),
                AdaptiveSessionKeyStat(key: "n", hitCount: 30, missCount: 0, timeToTypeMS: 200),
                AdaptiveSessionKeyStat(key: "d", hitCount: 30, missCount: 0, timeToTypeMS: 200),
                AdaptiveSessionKeyStat(key: "h", hitCount: 30, missCount: 0, timeToTypeMS: 200)
            ],
            transitions: [
                AdaptiveSessionTransitionStat(fromKey: "e", toKey: "d", count: 8, averageTimeMS: 310),
                AdaptiveSessionTransitionStat(fromKey: "t", toKey: "h", count: 8, averageTimeMS: 310)
            ],
            telemetry: AdaptiveSessionTelemetry(
                steps: [],
                missedDigraphs: [AdaptiveSessionDigraphStat(key: "n", previousKey: "i", count: 3)],
                correctionHotspots: []
            )
        )

        let result = AdaptiveHistoryResult(
            date: now,
            wpm: 50,
            accuracy: 96,
            adaptivePayload: payload,
            contributesToAdaptiveProfile: true
        )
        let snapshot = AdaptiveTypingEngine.makeDerivedSnapshot(
            results: [result],
            language: .english,
            settings: settings
        )

        let pairScores = snapshot.lessonGenerationContext.transitionNeedByPair
        #expect((pairScores["th"] ?? 0) > (pairScores["ed"] ?? 0))
        #expect((pairScores["in"] ?? 0) > 0.4)
    }

    @Test
    @MainActor
    func antiPlateauUnlockAllowsProgressWhenSingleKeyPlateaus() {
        var settings = AppSettings.default
        settings.adaptiveTargetWPM = 35 // targetMS = 342.8ms
        settings.adaptiveRecoverKeys = true

        // Top 6 English letters are e, t, a, o, i, n.
        // Master 5 of them cleanly, and keep "n" plateaued at 420ms (> 342.8ms, >= 0.65 confidence, >= 85% acc)
        // across 8 sessions so improvement is flat (< 4%).
        let start = Date(timeIntervalSince1970: 1_700_000_000)
        var results: [AdaptiveHistoryResult] = []
        for s in 0..<8 {
            let stats = [
                AdaptiveSessionKeyStat(key: "e", hitCount: 20, missCount: 0, timeToTypeMS: 210),
                AdaptiveSessionKeyStat(key: "t", hitCount: 20, missCount: 0, timeToTypeMS: 210),
                AdaptiveSessionKeyStat(key: "a", hitCount: 20, missCount: 0, timeToTypeMS: 210),
                AdaptiveSessionKeyStat(key: "o", hitCount: 20, missCount: 0, timeToTypeMS: 210),
                AdaptiveSessionKeyStat(key: "i", hitCount: 20, missCount: 0, timeToTypeMS: 210),
                AdaptiveSessionKeyStat(key: "n", hitCount: 18, missCount: 2, timeToTypeMS: 420)
            ]
            results.append(makeResult(date: start.addingTimeInterval(Double(s) * 3_600), keyStats: stats))
        }

        let snapshot = AdaptiveTypingEngine.makeDerivedSnapshot(
            results: results,
            language: .english,
            settings: settings
        )
        // Soft frontier unlock should expand beyond the initial 6 keys even though "n" plateaued.
        #expect(snapshot.analysis.activeAlphabetSize > 6)
        #expect(!snapshot.analysis.lessonSummary.isEmpty)
    }

    @Test
    @MainActor
    func syntheticLearnerBenchmarkProvesConvergenceAndRetention() {
        var settings = AppSettings.default
        settings.adaptiveTargetWPM = 40 // targetMS = 300ms
        settings.adaptiveRecoverKeys = true

        // Simulate a learner with:
        // - Fast baseline on most keys (improving each time practiced)
        // - One stubborn key ("n") that plateaus at ~370ms (confidence ~0.81, 92% accuracy)
        // - A 10-day break after session 20
        var trueLatencyMS: [String: Double] = [:]
        var results: [AdaptiveHistoryResult] = []
        var clock = Date().addingTimeInterval(-35 * 86_400)

        for sessionIndex in 0..<30 {
            if sessionIndex == 20 {
                clock = clock.addingTimeInterval(10 * 86_400) // 10-day break
            } else {
                clock = clock.addingTimeInterval(3_600)
            }

            let derived = AdaptiveTypingEngine.makeDerivedSnapshot(
                results: results,
                language: .english,
                settings: settings
            )

            if sessionIndex == 21 {
                // After a 10-day break, keys with lower stability should enter spaced review.
                #expect(!derived.lessonGenerationContext.reviewKeys.isEmpty)
            }

            let lesson = AdaptiveTypingEngine.makeLesson(
                settings: settings,
                language: .english,
                results: results
            )
            #expect(!lesson.text.isEmpty)

            // Simulate typing the generated lesson.
            let words = lesson.text.split(separator: " ")
            var counts: [String: Int] = [:]
            for ch in lesson.text where ch.isLetter {
                counts[String(ch).lowercased(), default: 0] += 1
            }

            var keyStats: [AdaptiveSessionKeyStat] = []
            for (key, hitCount) in counts.sorted(by: { $0.key < $1.key }) {
                let current = trueLatencyMS[key] ?? (key == "n" ? 375.0 : 390.0)
                // Practice improves latency toward 210ms (except stubborn "n" which floors at 365ms).
                let floorMS = key == "n" ? 365.0 : 210.0
                let nextMS = max(floorMS, current - Double(min(hitCount, 12)) * 4.5)
                trueLatencyMS[key] = nextMS
                let misses = key == "n" ? max(1, hitCount / 14) : 0
                keyStats.append(
                    AdaptiveSessionKeyStat(
                        key: key,
                        hitCount: hitCount,
                        missCount: misses,
                        timeToTypeMS: nextMS
                    )
                )
            }

            let payload = AdaptiveSessionPayload(
                lesson: lesson.lessonState,
                keyStats: keyStats,
                transitions: []
            )
            results.append(
                AdaptiveHistoryResult(
                    date: clock,
                    wpm: Double(words.count) * 4.0,
                    accuracy: 96,
                    adaptivePayload: payload,
                    contributesToAdaptiveProfile: true
                )
            )
        }

        let finalSnapshot = AdaptiveTypingEngine.makeDerivedSnapshot(
            results: results,
            language: .english,
            settings: settings
        )
        // Despite "n" plateauing, the learner unlocks well beyond the initial 6 keys.
        #expect(finalSnapshot.analysis.activeAlphabetSize >= 10)
        #expect(finalSnapshot.analysis.readiness > 0.75)
    }

    private func makeResult(
        date: Date,
        keyStats: [AdaptiveSessionKeyStat],
        accuracy: Double = 96
    ) -> AdaptiveHistoryResult {
        AdaptiveHistoryResult(
            date: date,
            wpm: 45,
            accuracy: accuracy,
            adaptivePayload: AdaptiveSessionPayload(
                lesson: .empty,
                keyStats: keyStats,
                transitions: []
            ),
            contributesToAdaptiveProfile: true
        )
    }
}
