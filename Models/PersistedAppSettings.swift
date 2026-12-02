import Foundation

struct PersistedAppSettings: Codable, Sendable {
    var practiceModeRaw: String? = nil
    var sessionModeRaw: String? = AppSettings.default.sessionMode.rawValue
    var testLengthModeRaw: String? = AppSettings.default.testLengthMode.rawValue
    var testContentModeRaw: String? = AppSettings.default.testContentMode.rawValue
    var timeLimit: Int = AppSettings.default.timeLimit
    var useTimeCap: Bool = AppSettings.default.useTimeCap
    var wordLimit: Int = AppSettings.default.wordLimit
    var dailyGoalMinutes: Int = AppSettings.default.dailyGoalMinutes
    var adaptiveTargetWPM: Double = AppSettings.default.adaptiveTargetWPM
    var adaptiveAlphabetScale: Double = AppSettings.default.adaptiveAlphabetScale
    var adaptiveRecoverKeys: Bool = AppSettings.default.adaptiveRecoverKeys
    var adaptiveNaturalWords: Bool = AppSettings.default.adaptiveNaturalWords
    var adaptiveUnlockStrategyRaw: String = AppSettings.default.adaptiveUnlockStrategy.rawValue
    var keyboardLayoutRaw: String = AppSettings.default.keyboardLayout.rawValue
    var lessonLength: Double = AppSettings.default.lessonLength
    var repeatWords: Int = AppSettings.default.repeatWords
    var includeCapitals: Bool = false
    var includePunctuation: Bool = false
    var capitalsProbability: Double = AppSettings.default.capitalsProbability
    var punctuationProbability: Double = AppSettings.default.punctuationProbability
    var includeNumbers: Bool = false // Legacy decode-only
    var numbersUseBenford: Bool = AppSettings.default.numbersUseBenford
    var customTextLettersOnly: Bool = AppSettings.default.customTextLettersOnly
    var customTextLowercase: Bool = AppSettings.default.customTextLowercase
    var errorModeRaw: String = AppSettings.default.errorMode.rawValue
    var minAccuracy: Double = AppSettings.default.minAccuracy
    var autoRestart: Bool = AppSettings.default.autoRestart
    var caretStyleRaw: String = AppSettings.default.caretStyle.rawValue
    var caretColorRaw: String = AppSettings.default.caretColor.rawValue
    var caretColorRed: Double = AppSettings.default.caretColorRed
    var caretColorGreen: Double = AppSettings.default.caretColorGreen
    var caretColorBlue: Double = AppSettings.default.caretColorBlue
    var smoothCaret: Bool = AppSettings.default.smoothCaret
    var blinkRate: Double = AppSettings.default.blinkRate
    var paceCaret: Bool = false // Legacy decode-only
    var soundVolume: Double = AppSettings.default.soundVolume
    var keySoundPackRaw: String = AppSettings.default.keySoundPack.rawValue
    var errorSound: Bool = AppSettings.default.errorSound
    var fontSize: Double = AppSettings.default.fontSize
    var lineHeight: Double = AppSettings.default.lineHeight
    var letterSpacing: Double = AppSettings.default.letterSpacing
    var upcomingTextOpacity: Double = AppSettings.default.upcomingTextOpacity
    var noiseEnabled: Bool = AppSettings.default.noiseEnabled
    var noiseIntensity: Double = AppSettings.default.noiseIntensity
    var showLiveStats: Bool = AppSettings.default.showLiveStats
    var quickEnd: Bool = AppSettings.default.quickEnd
    var customAutoShuffle: Bool? = AppSettings.default.customAutoShuffle
    var customWordLimitEnabled: Bool = false // Legacy decode-only
    var themeRaw: String = AppSettings.default.themeRaw
    var languageRaw: String = AppSettings.default.languageRaw
    var customSnippetLibraries: [PersistedCustomSnippetLibrary] = [
        PersistedCustomSnippetLibrary(
            id: UUID(),
            name: "Custom Text",
            wordsRaw: ""
        )
    ]
    var selectedSnippetLibraryID: UUID? = nil

    nonisolated init() {}

    nonisolated init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        let d = AppSettings.default

        self.practiceModeRaw = try c.decodeIfPresent(String.self, forKey: .practiceModeRaw)
        self.sessionModeRaw = try c.decodeIfPresent(String.self, forKey: .sessionModeRaw) ?? d.sessionMode.rawValue
        self.testLengthModeRaw = try c.decodeIfPresent(String.self, forKey: .testLengthModeRaw) ?? d.testLengthMode.rawValue
        self.testContentModeRaw = try c.decodeIfPresent(String.self, forKey: .testContentModeRaw) ?? d.testContentMode.rawValue
        self.timeLimit = try c.decodeIfPresent(Int.self, forKey: .timeLimit) ?? d.timeLimit
        self.useTimeCap = try c.decodeIfPresent(Bool.self, forKey: .useTimeCap) ?? d.useTimeCap
        self.wordLimit = try c.decodeIfPresent(Int.self, forKey: .wordLimit) ?? d.wordLimit
        self.dailyGoalMinutes = try c.decodeIfPresent(Int.self, forKey: .dailyGoalMinutes) ?? d.dailyGoalMinutes
        self.adaptiveTargetWPM = try c.decodeIfPresent(Double.self, forKey: .adaptiveTargetWPM) ?? d.adaptiveTargetWPM
        self.adaptiveAlphabetScale = try c.decodeIfPresent(Double.self, forKey: .adaptiveAlphabetScale) ?? d.adaptiveAlphabetScale
        self.adaptiveRecoverKeys = try c.decodeIfPresent(Bool.self, forKey: .adaptiveRecoverKeys) ?? d.adaptiveRecoverKeys
        self.adaptiveNaturalWords = try c.decodeIfPresent(Bool.self, forKey: .adaptiveNaturalWords) ?? d.adaptiveNaturalWords
        self.adaptiveUnlockStrategyRaw = try c.decodeIfPresent(String.self, forKey: .adaptiveUnlockStrategyRaw) ?? d.adaptiveUnlockStrategy.rawValue
        self.keyboardLayoutRaw = try c.decodeIfPresent(String.self, forKey: .keyboardLayoutRaw) ?? d.keyboardLayout.rawValue
        self.lessonLength = try c.decodeIfPresent(Double.self, forKey: .lessonLength) ?? d.lessonLength
        self.repeatWords = try c.decodeIfPresent(Int.self, forKey: .repeatWords) ?? d.repeatWords
        self.includeCapitals = try c.decodeIfPresent(Bool.self, forKey: .includeCapitals) ?? false
        self.includePunctuation = try c.decodeIfPresent(Bool.self, forKey: .includePunctuation) ?? false
        self.capitalsProbability = try c.decodeIfPresent(Double.self, forKey: .capitalsProbability) ?? d.capitalsProbability
        self.punctuationProbability = try c.decodeIfPresent(Double.self, forKey: .punctuationProbability) ?? d.punctuationProbability
        self.includeNumbers = try c.decodeIfPresent(Bool.self, forKey: .includeNumbers) ?? false
        self.numbersUseBenford = try c.decodeIfPresent(Bool.self, forKey: .numbersUseBenford) ?? d.numbersUseBenford
        self.customTextLettersOnly = try c.decodeIfPresent(Bool.self, forKey: .customTextLettersOnly) ?? d.customTextLettersOnly
        self.customTextLowercase = try c.decodeIfPresent(Bool.self, forKey: .customTextLowercase) ?? d.customTextLowercase
        self.errorModeRaw = try c.decodeIfPresent(String.self, forKey: .errorModeRaw) ?? d.errorMode.rawValue
        self.minAccuracy = try c.decodeIfPresent(Double.self, forKey: .minAccuracy) ?? d.minAccuracy
        self.autoRestart = try c.decodeIfPresent(Bool.self, forKey: .autoRestart) ?? d.autoRestart
        self.caretStyleRaw = try c.decodeIfPresent(String.self, forKey: .caretStyleRaw) ?? d.caretStyle.rawValue
        self.caretColorRaw = try c.decodeIfPresent(String.self, forKey: .caretColorRaw) ?? d.caretColor.rawValue
        self.caretColorRed = try c.decodeIfPresent(Double.self, forKey: .caretColorRed) ?? d.caretColorRed
        self.caretColorGreen = try c.decodeIfPresent(Double.self, forKey: .caretColorGreen) ?? d.caretColorGreen
        self.caretColorBlue = try c.decodeIfPresent(Double.self, forKey: .caretColorBlue) ?? d.caretColorBlue
        self.smoothCaret = try c.decodeIfPresent(Bool.self, forKey: .smoothCaret) ?? d.smoothCaret
        self.blinkRate = try c.decodeIfPresent(Double.self, forKey: .blinkRate) ?? d.blinkRate
        self.paceCaret = try c.decodeIfPresent(Bool.self, forKey: .paceCaret) ?? false
        self.soundVolume = try c.decodeIfPresent(Double.self, forKey: .soundVolume) ?? d.soundVolume
        self.keySoundPackRaw = try c.decodeIfPresent(String.self, forKey: .keySoundPackRaw) ?? d.keySoundPack.rawValue
        self.errorSound = try c.decodeIfPresent(Bool.self, forKey: .errorSound) ?? d.errorSound
        self.fontSize = try c.decodeIfPresent(Double.self, forKey: .fontSize) ?? d.fontSize
        self.lineHeight = try c.decodeIfPresent(Double.self, forKey: .lineHeight) ?? d.lineHeight
        self.letterSpacing = try c.decodeIfPresent(Double.self, forKey: .letterSpacing) ?? d.letterSpacing
        self.upcomingTextOpacity = try c.decodeIfPresent(Double.self, forKey: .upcomingTextOpacity) ?? d.upcomingTextOpacity
        self.noiseEnabled = try c.decodeIfPresent(Bool.self, forKey: .noiseEnabled) ?? d.noiseEnabled
        self.noiseIntensity = try c.decodeIfPresent(Double.self, forKey: .noiseIntensity) ?? d.noiseIntensity
        self.showLiveStats = try c.decodeIfPresent(Bool.self, forKey: .showLiveStats) ?? d.showLiveStats
        self.quickEnd = try c.decodeIfPresent(Bool.self, forKey: .quickEnd) ?? d.quickEnd
        self.customAutoShuffle = try c.decodeIfPresent(Bool.self, forKey: .customAutoShuffle) ?? d.customAutoShuffle
        self.customWordLimitEnabled = try c.decodeIfPresent(Bool.self, forKey: .customWordLimitEnabled) ?? false
        self.themeRaw = try c.decodeIfPresent(String.self, forKey: .themeRaw) ?? d.themeRaw
        self.languageRaw = try c.decodeIfPresent(String.self, forKey: .languageRaw) ?? d.languageRaw
        self.customSnippetLibraries = try c.decodeIfPresent([PersistedCustomSnippetLibrary].self, forKey: .customSnippetLibraries) ?? [
            PersistedCustomSnippetLibrary(id: UUID(), name: "Custom Text", wordsRaw: "")
        ]
        self.selectedSnippetLibraryID = try c.decodeIfPresent(UUID.self, forKey: .selectedSnippetLibraryID)
    }
}

extension PersistedAppSettings {
    @MainActor
    init(_ settings: AppSettings) {
        self.practiceModeRaw = nil
        self.sessionModeRaw = settings.sessionMode.rawValue
        self.testLengthModeRaw = settings.testLengthMode.rawValue
        self.testContentModeRaw = settings.testContentMode.rawValue
        self.timeLimit = settings.timeLimit
        self.useTimeCap = settings.useTimeCap
        self.wordLimit = settings.wordLimit
        self.dailyGoalMinutes = settings.dailyGoalMinutes
        self.adaptiveTargetWPM = settings.adaptiveTargetWPM
        self.adaptiveAlphabetScale = settings.adaptiveAlphabetScale
        self.adaptiveRecoverKeys = settings.adaptiveRecoverKeys
        self.adaptiveNaturalWords = settings.adaptiveNaturalWords
        self.adaptiveUnlockStrategyRaw = settings.adaptiveUnlockStrategy.rawValue
        self.keyboardLayoutRaw = settings.keyboardLayout.rawValue
        self.lessonLength = settings.lessonLength
        self.repeatWords = settings.repeatWords
        self.includeCapitals = settings.capitalsProbability > 0
        self.includePunctuation = settings.punctuationProbability > 0
        self.capitalsProbability = settings.capitalsProbability
        self.punctuationProbability = settings.punctuationProbability
        self.numbersUseBenford = settings.numbersUseBenford
        self.customTextLettersOnly = settings.customTextLettersOnly
        self.customTextLowercase = settings.customTextLowercase
        self.errorModeRaw = settings.errorMode.rawValue
        self.minAccuracy = settings.minAccuracy
        self.autoRestart = settings.autoRestart
        self.caretStyleRaw = settings.caretStyle.rawValue
        self.caretColorRaw = settings.caretColor.rawValue
        self.caretColorRed = settings.caretColorRed
        self.caretColorGreen = settings.caretColorGreen
        self.caretColorBlue = settings.caretColorBlue
        self.smoothCaret = settings.smoothCaret
        self.blinkRate = settings.blinkRate
        self.soundVolume = settings.soundVolume
        self.keySoundPackRaw = settings.keySoundPack.rawValue
        self.errorSound = settings.errorSound
        self.fontSize = settings.fontSize
        self.lineHeight = settings.lineHeight
        self.letterSpacing = settings.letterSpacing
        self.upcomingTextOpacity = settings.upcomingTextOpacity
        self.noiseEnabled = settings.noiseEnabled
        self.noiseIntensity = settings.noiseIntensity
        self.showLiveStats = settings.showLiveStats
        self.quickEnd = settings.quickEnd
        self.customAutoShuffle = settings.customAutoShuffle
        self.themeRaw = settings.themeRaw
        self.languageRaw = settings.languageRaw
        self.customSnippetLibraries = settings.customSnippetLibraries.map(PersistedCustomSnippetLibrary.init)
        self.selectedSnippetLibraryID = settings.selectedSnippetLibraryID
    }

    @MainActor
    var appSettings: AppSettings {
        let keyboardLayout = KeyboardLayoutOption(rawValue: keyboardLayoutRaw) ?? .qwerty
        var settings = AppSettings(
            sessionMode: SessionMode(rawValue: sessionModeRaw ?? "") ?? .learning,
            testLengthMode: TestLengthMode(rawValue: testLengthModeRaw ?? "") ?? .time,
            testContentMode: TestContentMode(rawValue: testContentModeRaw ?? "") ?? .commonWords,
            timeLimit: timeLimit,
            useTimeCap: useTimeCap,
            wordLimit: wordLimit,
            dailyGoalMinutes: dailyGoalMinutes,
            adaptiveTargetWPM: adaptiveTargetWPM,
            adaptiveAlphabetScale: adaptiveAlphabetScale,
            adaptiveRecoverKeys: adaptiveRecoverKeys,
            adaptiveNaturalWords: adaptiveNaturalWords,
            adaptiveUnlockStrategy: AdaptiveUnlockStrategy(rawValue: adaptiveUnlockStrategyRaw) ?? .frequencyFirst,
            keyboardLayout: keyboardLayout,
            lessonLength: lessonLength,
            repeatWords: repeatWords,
            capitalsProbability: capitalsProbability > 0 ? capitalsProbability : (includeCapitals ? 0.2 : 0.0),
            punctuationProbability: punctuationProbability > 0 ? punctuationProbability : (includePunctuation ? 0.2 : 0.0),
            numbersUseBenford: numbersUseBenford,
            customTextLettersOnly: customTextLettersOnly,
            customTextLowercase: customTextLowercase,
            errorMode: ErrorMode(rawValue: errorModeRaw) ?? .off,
            minAccuracy: minAccuracy,
            autoRestart: autoRestart,
            caretStyle: CaretStyle(rawValue: caretStyleRaw) ?? .bar,
            caretColor: CaretColorPreset(rawValue: caretColorRaw) ?? .custom,
            caretColorRed: caretColorRed,
            caretColorGreen: caretColorGreen,
            caretColorBlue: caretColorBlue,
            smoothCaret: smoothCaret,
            blinkRate: blinkRate,
            soundVolume: soundVolume,
            keySoundPack: SoundPack(rawValue: keySoundPackRaw) ?? .off,
            errorSound: errorSound,
            fontSize: fontSize,
            lineHeight: lineHeight,
            letterSpacing: letterSpacing,
            upcomingTextOpacity: upcomingTextOpacity,
            noiseEnabled: noiseEnabled,
            noiseIntensity: noiseIntensity,
            showLiveStats: showLiveStats,
            quickEnd: quickEnd,
            customAutoShuffle: customAutoShuffle,
            themeRaw: themeRaw,
            languageRaw: languageRaw,
            customSnippetLibraries: customSnippetLibraries.map(\.snippetLibrary),
            selectedSnippetLibraryID: selectedSnippetLibraryID
        )
        settings.applyLegacyPracticeMode(LegacyPracticeMode(rawValue: practiceModeRaw ?? ""))
        return settings
    }
}

struct PersistedCustomSnippetLibrary: Codable, Sendable {
    var id: UUID
    var name: String
    var wordsRaw: String

    nonisolated init(id: UUID, name: String, wordsRaw: String) {
        self.id = id
        self.name = name
        self.wordsRaw = wordsRaw
    }

    nonisolated init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        self.id = try c.decodeIfPresent(UUID.self, forKey: .id) ?? UUID()
        self.name = try c.decodeIfPresent(String.self, forKey: .name) ?? "Custom Text"
        self.wordsRaw = try c.decodeIfPresent(String.self, forKey: .wordsRaw) ?? ""
    }
}

extension PersistedCustomSnippetLibrary {
    @MainActor
    init(_ library: CustomSnippetLibrary) {
        self.id = library.id
        self.name = library.name
        self.wordsRaw = library.wordsRaw
    }

    @MainActor
    var snippetLibrary: CustomSnippetLibrary {
        CustomSnippetLibrary(id: id, name: name, wordsRaw: wordsRaw)
    }
}
