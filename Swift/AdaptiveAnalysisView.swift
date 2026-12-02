import SwiftUI
import SwiftData
import Charts
import UniformTypeIdentifiers
#if os(macOS)
import AppKit
#endif

struct AdaptiveAnalysisView: View {
    @Bindable var appState: AppState
    @Environment(\.ds) private var ds
    @Environment(\.modelContext) private var modelContext

    @State private var activeTab: ProfileTab = .overview
    @State private var selectedRange: ProfileRange = .all
    @State private var chartMetric: ChartMetric = .wpm
    @State private var hoveredDate: Date?
    @State private var selectedKey: String?
    @State private var showQueuedKeys = false
    @State private var showAllSessions = false

    @State private var showImportPicker = false
    @State private var isImporting = false
    @State private var statusMessage: String?
    @State private var deletingSessionID: String?

    @State private var rangeProfile: AdaptiveTrainingProfileSnapshot

    init(appState: AppState) {
        self.appState = appState
        _rangeProfile = State(initialValue: appState.profileSnapshot)
    }

    private let calendar = Calendar.current

    private var allSessions: [TrainingProfileSession] {
        appState.trainingRuntime.sessions
    }

    private var filteredSessions: [TrainingProfileSession] {
        guard let start = selectedRange.startDate(from: .now) else {
            return allSessions
        }
        return allSessions.filter { $0.date >= start }
    }

    private var visibleProfile: AdaptiveTrainingProfileSnapshot {
        selectedRange == .all ? appState.profileSnapshot : rangeProfile
    }

    private var taskKey: ProfileTaskKey {
        ProfileTaskKey(
            range: selectedRange,
            sessionIDs: allSessions.map(\.id),
            language: appState.language,
            settings: appState.settings
        )
    }

    var body: some View {
        VStack(spacing: 0) {
            if isImporting || statusMessage != nil {
                statusBanner
            }

            if allSessions.isEmpty {
                emptyState
            } else {
                ScrollView {
                    VStack(alignment: .leading, spacing: 20) {
                        switch activeTab {
                        case .overview:
                            overviewContent
                        case .keys:
                            keyMasteryContent
                        }
                    }
                    .padding(24)
                    .frame(maxWidth: 1080, alignment: .leading)
                    .frame(maxWidth: .infinity)
                }
            }
        }
        .background(ds.background)
        .navigationTitle("Profile")
        .navigationSubtitle(headerSubtitle)
        .toolbar {
            ToolbarItem(placement: .principal) {
                Picker("Section", selection: $activeTab) {
                    ForEach(ProfileTab.allCases) { tab in
                        Text(tab.title).tag(tab)
                    }
                }
                .labelsHidden()
                .pickerStyle(.segmented)
                .fixedSize()
            }

            ToolbarItem(placement: .primaryAction) {
                Picker("Range", selection: $selectedRange) {
                    ForEach(ProfileRange.allCases) { range in
                        Text(range.title).tag(range)
                    }
                }
                .labelsHidden()
                .pickerStyle(.segmented)
                .fixedSize()
            }

            if #available(macOS 26.0, *) {
                ToolbarSpacer(.fixed, placement: .primaryAction)
            }

            ToolbarItem(placement: .primaryAction) {
                Menu {
                    Button("Import Data…") {
                        showImportPicker = true
                    }
                    .disabled(isImporting)

                    Button("Export JSON…") {
                        exportData()
                    }
                    .disabled(allSessions.isEmpty)
                } label: {
                    Image(systemName: "ellipsis")
                }
                .menuIndicator(.hidden)
                .help("Import or Export History")
            }
        }
        .fileImporter(
            isPresented: $showImportPicker,
            allowedContentTypes: [.json, .commaSeparatedText],
            allowsMultipleSelection: false
        ) { result in
            handleImport(result)
        }
        .task(id: taskKey) {
            if selectedRange == .all {
                rangeProfile = appState.profileSnapshot
            } else {
                let sessions = filteredSessions
                let language = appState.language
                let settings = appState.settings
                let built = await Task.detached(priority: .userInitiated) {
                    let store = AdaptiveTrainingRuntimeBuilder.buildProgressStore(
                        sessions: sessions,
                        dailyGoalMinutes: settings.dailyGoalMinutes
                    )
                    let runtime = AdaptiveTrainingRuntimeBuilder.snapshot(
                        from: store,
                        language: language,
                        settings: settings
                    )
                    return AdaptiveTrainingProfileBuilder.build(
                        runtime: runtime,
                        language: language,
                        settings: settings
                    )
                }.value
                if !Task.isCancelled {
                    rangeProfile = built
                }
            }

            if selectedKey == nil || visibleProfile.detail(for: selectedKey) == nil {
                selectedKey = visibleProfile.suggestedFocusKey
            }
        }
    }

    private var headerSubtitle: String {
        let count = filteredSessions.count
        let streak = appState.trainingRuntime.streakDays
        if streak >= 2 {
            return "\(count) \(count == 1 ? "session" : "sessions") · \(streak)-day streak"
        }
        return "\(count) \(count == 1 ? "session" : "sessions")"
    }

    // MARK: - Status Banner & Empty State

    private var statusBanner: some View {
        HStack(spacing: 10) {
            if isImporting {
                ProgressView()
                    .controlSize(.small)
            }
            if let statusMessage {
                Text(statusMessage)
                    .font(.callout)
                    .foregroundStyle(ds.primaryText)
            }
            Spacer()
            if !isImporting {
                Button("Dismiss") {
                    statusMessage = nil
                }
                .buttonStyle(.borderless)
                .font(.callout)
            }
        }
        .padding(.horizontal, 20)
        .padding(.vertical, 10)
        .background(ds.surfaceElevated)
        .overlay(alignment: .bottom) {
            Divider()
        }
    }

    private var emptyState: some View {
        ContentUnavailableView {
            Label("No Practice History Yet", systemImage: "keyboard")
        } description: {
            Text("Complete a typing session or import existing history to see your speed, accuracy, and key mastery.")
        } actions: {
            Button("Import Data…") {
                showImportPicker = true
            }
            .buttonStyle(.borderedProminent)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    // MARK: - Tab 1: Overview

    private var overviewContent: some View {
        VStack(alignment: .leading, spacing: 20) {
            kpiStrip
            progressChartCard
            HStack(alignment: .top, spacing: 16) {
                activityHeatmapCard
                focusSummaryCard
            }
            recentSessionsCard
        }
    }

    private var kpiStrip: some View {
        let avgWPM = filteredSessions.isEmpty
            ? 0
            : filteredSessions.map(\.wpm).reduce(0, +) / Double(filteredSessions.count)
        let bestWPM = filteredSessions.map(\.wpm).max() ?? 0
        let avgAccuracy = filteredSessions.isEmpty
            ? 0
            : filteredSessions.map(\.accuracy).reduce(0, +) / Double(filteredSessions.count)
        let goal = appState.trainingRuntime.dailyGoal

        return HStack(spacing: 12) {
            kpiTile(title: "Average Speed", value: "\(Int(avgWPM.rounded()))", unit: "WPM")
            kpiTile(title: "Best Speed", value: "\(Int(bestWPM.rounded()))", unit: "WPM")
            kpiTile(title: "Accuracy", value: "\(Int(avgAccuracy.rounded()))", unit: "%")
            kpiTile(
                title: "Daily Goal",
                value: goal.targetMinutes > 0 ? "\(goal.completedMinutes)/\(goal.targetMinutes)" : "Off",
                unit: goal.targetMinutes > 0 ? "min" : ""
            )
        }
    }

    private func kpiTile(title: String, value: String, unit: String) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(title)
                .font(.caption)
                .foregroundStyle(.secondary)
            HStack(alignment: .firstTextBaseline, spacing: 4) {
                Text(value)
                    .font(.system(size: 24, weight: .semibold, design: .rounded))
                    .monospacedDigit()
                    .foregroundStyle(ds.primaryText)
                if !unit.isEmpty {
                    Text(unit)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(16)
        .background(DSCardBackground())
    }

    private var progressChartCard: some View {
        let points = chartMetricPoints
        let hoveredPoint = hoveredDate.flatMap { date in
            points.min(by: { abs($0.date.timeIntervalSince(date)) < abs($1.date.timeIntervalSince(date)) })
        }

        return VStack(alignment: .leading, spacing: 14) {
            HStack {
                VStack(alignment: .leading, spacing: 2) {
                    Text("Progress")
                        .font(.headline)
                    if let hoveredPoint {
                        Text("\(hoveredPoint.date.formatted(date: .abbreviated, time: .shortened)) · \(Int(hoveredPoint.value.rounded())) \(chartMetric.unit)")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                            .monospacedDigit()
                    } else {
                        Text(chartMetric == .wpm ? "Words per minute over recent sessions" : "Typing accuracy over recent sessions")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                }

                Spacer()

                Picker("Metric", selection: $chartMetric) {
                    ForEach(ChartMetric.allCases) { metric in
                        Text(metric.title).tag(metric)
                    }
                }
                .labelsHidden()
                .pickerStyle(.segmented)
                .fixedSize()
            }

            if points.isEmpty {
                Text("No sessions in this range.")
                    .font(.callout)
                    .foregroundStyle(.secondary)
                    .frame(height: 190)
                    .frame(maxWidth: .infinity)
            } else {
                Chart {
                    ForEach(points) { point in
                        if points.count == 1 {
                            PointMark(
                                x: .value("Date", point.date),
                                y: .value(chartMetric.title, point.value)
                            )
                            .foregroundStyle(ds.accent)
                            .symbolSize(60)
                        } else {
                            LineMark(
                                x: .value("Date", point.date),
                                y: .value(chartMetric.title, point.value)
                            )
                            .interpolationMethod(.catmullRom)
                            .lineStyle(StrokeStyle(lineWidth: 2.2, lineCap: .round))
                            .foregroundStyle(ds.accent)

                            AreaMark(
                                x: .value("Date", point.date),
                                yStart: .value("Min", chartMetric == .accuracy ? 50 : 0),
                                yEnd: .value(chartMetric.title, point.value)
                            )
                            .interpolationMethod(.catmullRom)
                            .foregroundStyle(
                                LinearGradient(
                                    colors: [ds.accent.opacity(0.18), ds.accent.opacity(0.0)],
                                    startPoint: .top,
                                    endPoint: .bottom
                                )
                            )
                        }
                    }

                    if let hoveredPoint {
                        RuleMark(x: .value("Selected", hoveredPoint.date))
                            .foregroundStyle(ds.borderSubtle)
                        PointMark(
                            x: .value("Selected", hoveredPoint.date),
                            y: .value(chartMetric.title, hoveredPoint.value)
                        )
                        .foregroundStyle(ds.accent)
                        .symbolSize(55)
                    }
                }
                .chartYScale(domain: chartMetric == .accuracy ? 50...100 : 0...chartMaxWPM)
                .chartXSelection(value: $hoveredDate)
                .frame(height: 190)
            }
        }
        .padding(18)
        .background(DSCardBackground())
    }

    private var chartMetricPoints: [ProfileChartPoint] {
        let sorted = filteredSessions.sorted { $0.date < $1.date }
        guard !sorted.isEmpty else { return [] }
        var ema: Double?
        let alpha = 0.35
        return sorted.map { session in
            let raw = chartMetric == .wpm ? session.wpm : session.accuracy
            let smoothed = ema.map { $0 + (raw - $0) * alpha } ?? raw
            ema = smoothed
            return ProfileChartPoint(id: session.id, date: session.date, value: smoothed)
        }
    }

    private var chartMaxWPM: Double {
        let peak = filteredSessions.map(\.wpm).max() ?? 80
        return max(60, ceil((peak + 15) / 10) * 10)
    }

    private var activityHeatmapCard: some View {
        let weeks = buildRecentActivityWeeks(weekCount: 18)
        let maxCount = max(1, weeks.flatMap { $0 }.map(\.count).max() ?? 1)

        return VStack(alignment: .leading, spacing: 14) {
            HStack {
                Text("Practice Activity")
                    .font(.headline)
                Spacer()
                Text("Last 18 weeks")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }

            HStack(spacing: 4) {
                ForEach(Array(weeks.enumerated()), id: \.offset) { _, week in
                    VStack(spacing: 4) {
                        ForEach(week) { cell in
                            RoundedRectangle(cornerRadius: 3, style: .continuous)
                                .fill(activityColor(count: cell.count, maxCount: maxCount))
                                .frame(width: 14, height: 14)
                                .overlay(
                                    RoundedRectangle(cornerRadius: 3, style: .continuous)
                                        .stroke(cell.isToday ? ds.primaryText.opacity(0.45) : Color.clear, lineWidth: 1)
                                )
                                .help("\(cell.date.formatted(date: .abbreviated, time: .omitted)): \(cell.count) \(cell.count == 1 ? "session" : "sessions")")
                        }
                    }
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .padding(18)
        .frame(maxWidth: .infinity, minHeight: 176, alignment: .topLeading)
        .background(DSCardBackground())
    }

    private var focusSummaryCard: some View {
        let activeCount = visibleProfile.analysis.activeAlphabetSize
        let totalKeys = max(activeCount, visibleProfile.analysis.allKeys.count)
        let focusKey = visibleProfile.analysis.currentLesson.focusedKey
        let focusDetail = visibleProfile.detail(for: focusKey)
        let latestEvent = visibleProfile.recentEvents.first

        return VStack(alignment: .leading, spacing: 12) {
            HStack {
                Text("Current Focus")
                    .font(.headline)
                Spacer()
                Text("\(activeCount) / \(totalKeys) keys active")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .monospacedDigit()
            }

            if let focusKey {
                HStack(spacing: 12) {
                    Text(focusKey.uppercased())
                        .font(.system(size: 18, weight: .semibold, design: .monospaced))
                        .frame(width: 40, height: 40)
                        .background(
                            RoundedRectangle(cornerRadius: 10, style: .continuous)
                                .fill(ds.accent.opacity(0.14))
                        )
                        .foregroundStyle(ds.accent)

                    VStack(alignment: .leading, spacing: 2) {
                        Text("Practicing \(focusKey.uppercased())")
                            .font(.subheadline.weight(.medium))
                        if let detail = focusDetail, detail.hits + detail.misses > 0 {
                            Text("\(Int((detail.accuracy * 100).rounded()))% accuracy · \(speedText(fromMS: detail.latestTimeMS))")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                                .monospacedDigit()
                        } else {
                            Text("Warming up new key")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                    }
                }
            } else {
                Text("All unlocked keys are at target speed.")
                    .font(.callout)
                    .foregroundStyle(.secondary)
            }

            if !visibleProfile.analysis.lessonSummary.isEmpty {
                Text(visibleProfile.analysis.lessonSummary)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .lineLimit(2)
            } else if let latestEvent {
                Text("\(latestEvent.title): \(latestEvent.detail)")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .lineLimit(2)
            }
        }
        .padding(18)
        .frame(maxWidth: .infinity, minHeight: 176, alignment: .topLeading)
        .background(DSCardBackground())
    }

    private var recentSessionsCard: some View {
        let sorted = filteredSessions.sorted { $0.date > $1.date }
        let displayed = showAllSessions ? sorted : Array(sorted.prefix(10))

        return VStack(alignment: .leading, spacing: 12) {
            HStack {
                Text("Recent Sessions")
                    .font(.headline)
                Spacer()
                if sorted.count > 10 {
                    Button(showAllSessions ? "Show Less" : "Show All (\(sorted.count))") {
                        showAllSessions.toggle()
                    }
                    .buttonStyle(.borderless)
                    .font(.callout)
                }
            }

            VStack(spacing: 0) {
                ForEach(Array(displayed.enumerated()), id: \.element.id) { index, session in
                    HStack(spacing: 12) {
                        Text(session.modeDescriptor.sessionMode == .learning ? "Learning" : "Test")
                            .font(.caption.weight(.medium))
                            .lineLimit(1)
                            .fixedSize()
                            .padding(.horizontal, 8)
                            .padding(.vertical, 3)
                            .background(Capsule().fill(ds.surfaceElevated))
                            .foregroundStyle(.secondary)

                        Text("\(Int(session.wpm.rounded())) WPM")
                            .font(.system(.callout, design: .monospaced).weight(.medium))
                            .frame(width: 74, alignment: .leading)

                        Text("\(Int(session.accuracy.rounded()))%")
                            .font(.system(.callout, design: .monospaced))
                            .foregroundStyle(.secondary)
                            .frame(width: 48, alignment: .leading)

                        Text(session.date, format: .dateTime.month().day().hour().minute())
                            .font(.caption)
                            .foregroundStyle(.secondary)

                        Spacer()

                        Button(role: .destructive) {
                            deleteSession(session)
                        } label: {
                            Image(systemName: "trash")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                        .buttonStyle(.borderless)
                        .disabled(isImporting || deletingSessionID != nil)
                        .opacity(deletingSessionID == session.id ? 0.4 : 1)
                    }
                    .padding(.vertical, 8)

                    if index < displayed.count - 1 {
                        Divider().opacity(0.45)
                    }
                }
            }
        }
        .padding(18)
        .background(DSCardBackground())
    }

    // MARK: - Tab 2: Key Mastery

    private var keyMasteryContent: some View {
        VStack(alignment: .leading, spacing: 20) {
            keyboardAndInspectorCard
            keyProgressTableCard
        }
    }

    private var keyboardAndInspectorCard: some View {
        let keyMap = Dictionary(uniqueKeysWithValues: visibleProfile.analysis.allKeys.map { ($0.key, $0) })
        let detail = visibleProfile.detail(for: selectedKey ?? visibleProfile.suggestedFocusKey)

        return VStack(alignment: .leading, spacing: 18) {
            HStack {
                Text("Keyboard Mastery")
                    .font(.headline)
                Spacer()
                Text("Click any key to inspect")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }

            VStack(spacing: 6) {
                ForEach(Array(qwertyLetterRows.enumerated()), id: \.offset) { rowIndex, row in
                    HStack(spacing: 6) {
                        if rowIndex == 1 { Spacer().frame(width: 16) }
                        if rowIndex == 2 { Spacer().frame(width: 36) }
                        ForEach(row, id: \.self) { key in
                            let profile = keyMap[key]
                            let isSelected = (detail?.key == key)
                            Button {
                                selectedKey = key
                            } label: {
                                keyCapView(key: key, profile: profile, isSelected: isSelected)
                            }
                            .buttonStyle(.plain)
                        }
                    }
                }
            }
            .frame(maxWidth: .infinity)

            if let detail {
                Divider().opacity(0.5)

                HStack(alignment: .center, spacing: 20) {
                    VStack(alignment: .leading, spacing: 4) {
                        HStack(spacing: 8) {
                            Text(detail.key.uppercased())
                                .font(.system(size: 22, weight: .semibold, design: .monospaced))
                            Text(detail.stateLabel)
                                .font(.caption.weight(.medium))
                                .lineLimit(1)
                                .fixedSize()
                                .padding(.horizontal, 8)
                                .padding(.vertical, 3)
                                .background(Capsule().fill(ds.surfaceElevated))
                                .foregroundStyle(.secondary)
                        }
                        Text("\(detail.hits) hits · \(detail.misses) misses")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                            .monospacedDigit()
                    }

                    Spacer()

                    let engineProfile = visibleProfile.analysis.allKeys.first(where: { $0.key == detail.key })
                    HStack(spacing: 18) {
                        inspectorStat("Speed", speedText(fromMS: detail.latestTimeMS))
                        inspectorStat("Best", speedText(fromMS: detail.bestTimeMS))
                        inspectorStat(
                            "Accuracy",
                            detail.hits + detail.misses > 0
                                ? "\(Int((detail.accuracy * 100).rounded()))%"
                                : "—"
                        )
                        if let engineProfile, engineProfile.samples > 0 {
                            inspectorStat(
                                "Stability",
                                String(format: "%.1fd", engineProfile.stabilityDays)
                            )
                            inspectorStat(
                                "Retention",
                                engineProfile.isDueForReview
                                    ? "Review"
                                    : "\(Int((engineProfile.retrievability * 100).rounded()))%"
                            )
                        }
                    }
                }

                let transitions = (detail.incomingTransitions + detail.outgoingTransitions).prefix(4)
                if !transitions.isEmpty {
                    HStack(spacing: 8) {
                        Text("Slowest pairs:")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                        ForEach(Array(transitions), id: \.id) { item in
                            Text("\(item.pair.uppercased()) · \(Int(item.averageTimeMS.rounded()))ms")
                                .font(.system(.caption, design: .monospaced))
                                .lineLimit(1)
                                .fixedSize()
                                .padding(.horizontal, 8)
                                .padding(.vertical, 4)
                                .background(RoundedRectangle(cornerRadius: 6).fill(ds.surfaceElevated))
                        }
                    }
                }
            }
        }
        .padding(18)
        .background(DSCardBackground())
    }

    private func keyCapView(key: String, profile: AdaptiveKeyProfile?, isSelected: Bool) -> some View {
        let attempts = (profile?.hits ?? 0) + (profile?.misses ?? 0)
        let accuracy = attempts > 0 ? (profile?.accuracy ?? 0) : nil
        let bgColor: Color = {
            guard let profile, profile.isIncluded else { return ds.surfaceElevated.opacity(0.55) }
            guard let accuracy else { return ds.surfaceElevated }
            if accuracy >= 0.94 && (profile.confidence ?? 0) >= 0.95 {
                return ds.success.opacity(0.22)
            }
            if accuracy < 0.85 {
                return ds.error.opacity(0.20)
            }
            return ds.accent.opacity(0.18)
        }()

        return VStack(spacing: 2) {
            Text(key.uppercased())
                .font(.system(size: 13, weight: .semibold, design: .monospaced))
                .foregroundStyle(profile?.isIncluded == true ? ds.primaryText : .secondary)
            Text(attempts > 0 ? "\(Int(((accuracy ?? 0) * 100).rounded()))%" : "—")
                .font(.system(size: 9.5, design: .monospaced))
                .foregroundStyle(.secondary)
        }
        .frame(width: 48, height: 44)
        .background(
            RoundedRectangle(cornerRadius: 8, style: .continuous)
                .fill(bgColor)
        )
        .overlay(
            RoundedRectangle(cornerRadius: 8, style: .continuous)
                .stroke(isSelected ? ds.accent : ds.borderSubtle, lineWidth: isSelected ? 1.8 : 0.8)
        )
    }

    private func inspectorStat(_ label: String, _ value: String) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(label)
                .font(.caption)
                .foregroundStyle(.secondary)
            Text(value)
                .font(.system(.body, design: .monospaced).weight(.medium))
                .monospacedDigit()
        }
    }

    private var keyProgressTableCard: some View {
        let keys = visibleProfile.analysis.allKeys.filter {
            showQueuedKeys || $0.isIncluded || ($0.hits + $0.misses) > 0
        }

        return VStack(alignment: .leading, spacing: 12) {
            HStack {
                Text("Key Breakdown")
                    .font(.headline)
                Spacer()
                Toggle("Show queued keys", isOn: $showQueuedKeys)
                    .toggleStyle(.checkbox)
                    .font(.caption)
            }

            VStack(spacing: 0) {
                HStack {
                    Text("Key").frame(width: 44, alignment: .leading)
                    Text("Speed").frame(width: 90, alignment: .leading)
                    Text("Accuracy").frame(width: 80, alignment: .leading)
                    Text("Hits / Miss").frame(width: 100, alignment: .leading)
                    Spacer()
                }
                .font(.caption)
                .foregroundStyle(.secondary)
                .padding(.bottom, 6)

                Divider().opacity(0.5)

                ForEach(keys, id: \.key) { item in
                    let attempts = item.hits + item.misses
                    HStack {
                        Text(item.key.uppercased())
                            .font(.system(.callout, design: .monospaced).weight(.semibold))
                            .frame(width: 44, alignment: .leading)
                        Text(speedText(fromMS: item.latestTimeMS))
                            .font(.system(.callout, design: .monospaced))
                            .frame(width: 90, alignment: .leading)
                        Text(attempts > 0 ? "\(Int((item.accuracy * 100).rounded()))%" : "—")
                            .font(.system(.callout, design: .monospaced))
                            .foregroundStyle(attempts == 0 ? .secondary : (item.accuracy < 0.85 ? ds.error : ds.primaryText))
                            .frame(width: 80, alignment: .leading)
                        Text(attempts > 0 ? "\(item.hits) / \(item.misses)" : "—")
                            .font(.system(.callout, design: .monospaced))
                            .foregroundStyle(.secondary)
                            .frame(width: 100, alignment: .leading)
                        Spacer()
                    }
                    .padding(.vertical, 6)
                    Divider().opacity(0.35)
                }
            }
        }
        .padding(18)
        .background(DSCardBackground())
    }

    // MARK: - Helpers & Persistence Actions

    private let qwertyLetterRows: [[String]] = [
        ["q", "w", "e", "r", "t", "y", "u", "i", "o", "p"],
        ["a", "s", "d", "f", "g", "h", "j", "k", "l"],
        ["z", "x", "c", "v", "b", "n", "m"],
    ]

    private func speedText(fromMS ms: Double?) -> String {
        guard let ms, ms.isFinite, ms > 0 else { return "—" }
        let wpm = 60_000 / (ms * 5)
        return "\(Int(wpm.rounded())) WPM"
    }

    private func buildRecentActivityWeeks(weekCount: Int) -> [[ProfileActivityCell]] {
        let today = calendar.startOfDay(for: .now)
        let weekday = calendar.component(.weekday, from: today)
        let daysFromMonday = (weekday + 5) % 7
        guard let currentWeekStart = calendar.date(byAdding: .day, value: -daysFromMonday, to: today),
              let start = calendar.date(byAdding: .day, value: -((weekCount - 1) * 7), to: currentWeekStart) else {
            return []
        }

        let counts = Dictionary(
            grouping: allSessions.map { calendar.startOfDay(for: $0.date) },
            by: { $0 }
        ).mapValues(\.count)

        let totalDays = weekCount * 7
        let cells = (0..<totalDays).compactMap { offset -> ProfileActivityCell? in
            guard let date = calendar.date(byAdding: .day, value: offset, to: start) else { return nil }
            let day = calendar.startOfDay(for: date)
            return ProfileActivityCell(
                date: day,
                count: counts[day, default: 0],
                isToday: calendar.isDateInToday(day)
            )
        }

        return stride(from: 0, to: cells.count, by: 7).map { index in
            Array(cells[index..<min(index + 7, cells.count)])
        }
    }

    private func activityColor(count: Int, maxCount: Int) -> Color {
        guard count > 0 else { return ds.surfaceElevated }
        let ratio = Double(count) / Double(maxCount)
        if ratio < 0.34 { return ds.accent.opacity(0.28) }
        if ratio < 0.67 { return ds.accent.opacity(0.56) }
        return ds.accent.opacity(0.88)
    }

    private func deleteSession(_ session: TrainingProfileSession) {
        deletingSessionID = session.id
        let container = modelContext.container
        let key = session.deduplicationKey
        Task {
            let store = HistoryStoreActor(modelContainer: container)
            do {
                let deleted = try await store.deleteSession(matching: key)
                await MainActor.run {
                    deletingSessionID = nil
                    if deleted {
                        appState.reloadTrainingHistory(from: container)
                    } else {
                        statusMessage = "Could not locate the stored session to delete."
                    }
                }
            } catch {
                await MainActor.run {
                    deletingSessionID = nil
                    statusMessage = "Delete failed: \(error.localizedDescription)"
                }
            }
        }
    }

    private func handleImport(_ result: Result<[URL], Error>) {
        switch result {
        case .success(let urls):
            guard let fileURL = urls.first else { return }
            isImporting = true
            statusMessage = "Importing \(fileURL.lastPathComponent)…"

            let container = modelContext.container
            Task {
                do {
                    let importer = HistoryStoreActor(modelContainer: container)
                    let loadResult = try await Task.detached(priority: .userInitiated) {
                        try HistoryImportPipeline.loadSessionBatch(from: fileURL)
                    }.value
                    let imported = try await importer.importSessions(loadResult.sessions)
                    await MainActor.run {
                        appState.reloadTrainingHistory(from: container)
                        isImporting = false
                        if loadResult.discardedRowCount > 0 {
                            statusMessage = imported.summaryText + " · skipped \(loadResult.discardedRowCount) malformed CSV rows"
                        } else {
                            statusMessage = imported.summaryText
                        }
                    }
                } catch {
                    await MainActor.run {
                        isImporting = false
                        statusMessage = "Import failed: \(error.localizedDescription)"
                    }
                }
            }
        case .failure(let error):
            isImporting = false
            statusMessage = "Import canceled: \(error.localizedDescription)"
        }
    }

    private func exportData() {
        let normalizedSessions = allSessions.sorted { $0.date < $1.date }
        let package = HistoryTransferPackage(
            exportedAt: .now,
            sessions: normalizedSessions.map(\.historyTransferSession)
        )

        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        encoder.dateEncodingStrategy = .iso8601

        #if os(macOS)
        do {
            let payload = try encoder.encode(package)
            presentExportPanel(for: payload)
        } catch {
            statusMessage = "Export failed: \(error.localizedDescription)"
        }
        #endif
    }

    #if os(macOS)
    @MainActor
    private func presentExportPanel(for payload: Data) {
        let savePanel = NSSavePanel()
        savePanel.allowedContentTypes = [.json]
        savePanel.canCreateDirectories = true
        savePanel.isExtensionHidden = false
        savePanel.nameFieldStringValue = "typa-history.json"

        let completion: (NSApplication.ModalResponse) -> Void = { response in
            guard response == .OK, let destinationURL = savePanel.url else {
                statusMessage = "Export canceled."
                return
            }

            do {
                try payload.write(to: destinationURL, options: .atomic)
                statusMessage = "Exported to \(destinationURL.lastPathComponent)"
            } catch {
                statusMessage = "Export failed: \(error.localizedDescription)"
            }
        }

        if let targetWindow = NSApp.keyWindow ?? NSApp.mainWindow {
            savePanel.beginSheetModal(for: targetWindow, completionHandler: completion)
        } else {
            savePanel.begin(completionHandler: completion)
        }
    }
    #endif
}

private enum ProfileTab: String, CaseIterable, Identifiable {
    case overview
    case keys

    var id: String { rawValue }
    var title: String {
        switch self {
        case .overview: return "Overview"
        case .keys: return "Key Mastery"
        }
    }
}

private enum ProfileRange: String, CaseIterable, Identifiable {
    case week
    case month
    case all

    var id: String { rawValue }
    var title: String {
        switch self {
        case .week: return "7D"
        case .month: return "30D"
        case .all: return "All"
        }
    }

    func startDate(from reference: Date) -> Date? {
        let calendar = Calendar.current
        switch self {
        case .week:
            return calendar.date(byAdding: .day, value: -7, to: reference)
        case .month:
            return calendar.date(byAdding: .day, value: -30, to: reference)
        case .all:
            return nil
        }
    }
}

private enum ChartMetric: String, CaseIterable, Identifiable {
    case wpm
    case accuracy

    var id: String { rawValue }
    var title: String {
        switch self {
        case .wpm: return "WPM"
        case .accuracy: return "Accuracy"
        }
    }
    var unit: String {
        switch self {
        case .wpm: return "WPM"
        case .accuracy: return "%"
        }
    }
}

private struct ProfileChartPoint: Identifiable {
    let id: String
    let date: Date
    let value: Double
}

private struct ProfileActivityCell: Identifiable {
    var id: Date { date }
    let date: Date
    let count: Int
    let isToday: Bool
}

private struct ProfileTaskKey: Equatable {
    let range: ProfileRange
    let sessionIDs: [String]
    let language: Language
    let settings: AppSettings
}
