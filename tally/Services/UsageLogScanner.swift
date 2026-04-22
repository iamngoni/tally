import Foundation

struct UsageLogScanner {
    private let fileManager = FileManager.default
    private let calendar = Calendar.current
    private let fractionalISOFormatter: ISO8601DateFormatter = {
        let formatter = ISO8601DateFormatter()
        formatter.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        return formatter
    }()
    private let plainISOFormatter = ISO8601DateFormatter()
    private let historyStartDate: Date
    private let maxFilesPerAgent = 700
    private let maxFilesPerRoot = 500
    private let maxBytesPerFile: UInt64 = 128 * 1024

    init() {
        let today = Calendar.current.startOfDay(for: .now)
        historyStartDate = Calendar.current.date(byAdding: .day, value: -370, to: today) ?? .distantPast
    }

    func loadSnapshot() -> UsageSnapshot {
        var samples: [UsageSample] = []
        var scannedFileCount = 0
        var skippedFileCount = 0
        var errors: [String] = []

        let home = fileManager.homeDirectoryForCurrentUser
        let codexRoots = [
            home.appendingPathComponent(".codex/sessions"),
            home.appendingPathComponent(".codex/archived_sessions")
        ]
        let claudeRoots = [
            home.appendingPathComponent(".claude/projects")
        ]

        for file in prioritizedFiles(roots: codexRoots, suffix: "jsonl") {
            do {
                samples.append(contentsOf: try parseCodexFile(file))
                scannedFileCount += 1
            } catch {
                skippedFileCount += 1
                errors.append(file.url.lastPathComponent)
            }
        }

        for file in prioritizedFiles(roots: claudeRoots, suffix: "jsonl") {
            do {
                samples.append(contentsOf: try parseClaudeFile(file))
                scannedFileCount += 1
            } catch {
                skippedFileCount += 1
                errors.append(file.url.lastPathComponent)
            }
        }

        return UsageSnapshot(
            generatedAt: .now,
            dailyUsage: aggregate(samples),
            scannedFileCount: scannedFileCount,
            skippedFileCount: skippedFileCount,
            errors: Array(errors.prefix(6))
        )
    }

    private func prioritizedFiles(roots: [URL], suffix: String) -> [UsageLogFile] {
        roots.flatMap { root in
            logFiles(root: root, suffix: suffix)
        }
        .sorted { lhs, rhs in
            lhs.modifiedAt > rhs.modifiedAt
        }
        .prefix(maxFilesPerAgent)
        .map { $0 }
    }

    private func logFiles(root: URL, suffix: String) -> [UsageLogFile] {
        guard fileManager.fileExists(atPath: root.path) else {
            return []
        }

        guard let enumerator = fileManager.enumerator(
            at: root,
            includingPropertiesForKeys: [.isRegularFileKey, .contentModificationDateKey, .fileSizeKey],
            options: [.skipsPackageDescendants]
        ) else {
            return []
        }

        var files: [UsageLogFile] = []

        for case let fileURL as URL in enumerator where fileURL.pathExtension == suffix {
            guard
                let values = try? fileURL.resourceValues(forKeys: [.isRegularFileKey, .contentModificationDateKey, .fileSizeKey]),
                values.isRegularFile == true,
                let modifiedAt = values.contentModificationDate
            else {
                continue
            }

            if modifiedAt < historyStartDate {
                continue
            }

            files.append(UsageLogFile(
                url: fileURL,
                modifiedAt: modifiedAt,
                size: UInt64(values.fileSize ?? 0)
            ))
        }

        return files
            .sorted { lhs, rhs in
                lhs.modifiedAt > rhs.modifiedAt
            }
            .prefix(maxFilesPerRoot)
            .map { $0 }
    }

    private func parseCodexFile(_ file: UsageLogFile) throws -> [UsageSample] {
        var currentModel = "codex"
        var latestDate: Date?
        var latestModel = "codex"
        var latestUsage: TokenUsage?
        let tokenNeedle = Data("\"token_count\"".utf8)
        let modelNeedle = Data("\"model\"".utf8)

        try forEachLineData(in: file.url, maximumBytes: maxBytesPerFile) { lineData in
            let hasTokenCount = lineData.range(of: tokenNeedle) != nil
            let hasModel = lineData.range(of: modelNeedle) != nil

            guard hasTokenCount || hasModel else {
                return
            }

            guard let line = String(data: lineData, encoding: .utf8) else {
                return
            }

            guard let object = parseJSONObject(line) else {
                return
            }

            if let payload = object["payload"] as? [String: Any],
               let model = payload["model"] as? String,
               !model.isEmpty {
                currentModel = model
            }

            guard hasTokenCount else {
                return
            }

            guard
                let timestamp = object["timestamp"] as? String,
                let date = parseDate(timestamp),
                let payload = object["payload"] as? [String: Any],
                payload["type"] as? String == "token_count",
                let info = payload["info"] as? [String: Any],
                let totalUsage = info["total_token_usage"] as? [String: Any]
            else {
                return
            }

            let currentUsage = tokenUsage(from: totalUsage)
            latestDate = date
            latestModel = currentModel
            latestUsage = currentUsage
        }

        guard
            let latestDate,
            latestDate >= historyStartDate,
            let latestUsage,
            !latestUsage.isEmpty
        else {
            return []
        }

        return [
            UsageSample(
                date: latestDate,
                agent: .codex,
                model: latestModel,
                usage: latestUsage,
                cost: PricingCatalog.estimatedCost(for: latestUsage, model: latestModel, agent: .codex)
            )
        ]
    }

    private func parseClaudeFile(_ file: UsageLogFile) throws -> [UsageSample] {
        var samples: [UsageSample] = []
        let compactAssistantNeedle = Data("\"type\":\"assistant\"".utf8)
        let spacedAssistantNeedle = Data("\"type\": \"assistant\"".utf8)
        let usageNeedle = Data("\"usage\"".utf8)

        try forEachLineData(in: file.url, maximumBytes: maxBytesPerFile) { lineData in
            guard
                lineData.range(of: compactAssistantNeedle) != nil || lineData.range(of: spacedAssistantNeedle) != nil,
                lineData.range(of: usageNeedle) != nil,
                let line = String(data: lineData, encoding: .utf8)
            else {
                return
            }

            guard
                let object = parseJSONObject(line),
                object["type"] as? String == "assistant",
                let timestamp = object["timestamp"] as? String,
                let date = parseDate(timestamp),
                let message = object["message"] as? [String: Any],
                let usageObject = message["usage"] as? [String: Any]
            else {
                return
            }

            guard date >= historyStartDate else {
                return
            }

            let model = message["model"] as? String ?? "claude"
            let usage = TokenUsage(
                inputTokens: intValue(usageObject["input_tokens"]),
                cachedInputTokens: 0,
                cacheCreationInputTokens: intValue(usageObject["cache_creation_input_tokens"]),
                cacheReadInputTokens: intValue(usageObject["cache_read_input_tokens"]),
                outputTokens: intValue(usageObject["output_tokens"]),
                reasoningOutputTokens: 0,
                totalTokens: 0
            )

            guard !usage.isEmpty else {
                return
            }

            samples.append(UsageSample(
                date: date,
                agent: .claude,
                model: model,
                usage: usage,
                cost: PricingCatalog.estimatedCost(for: usage, model: model, agent: .claude)
            ))
        }

        return samples
    }

    private func forEachLineData(in fileURL: URL, maximumBytes: UInt64, body: (Data) throws -> Void) throws {
        let handle = try FileHandle(forReadingFrom: fileURL)
        defer {
            try? handle.close()
        }

        let size = try handle.seekToEnd()
        let startOffset = size > maximumBytes ? size - maximumBytes : 0
        try handle.seek(toOffset: startOffset)

        let newline = Data([0x0A])
        var buffer = Data()
        var shouldDropPartialLine = startOffset > 0

        while true {
            let chunk = try handle.read(upToCount: 1024 * 1024) ?? Data()
            if chunk.isEmpty {
                break
            }

            buffer.append(chunk)

            if shouldDropPartialLine {
                guard let range = buffer.firstRange(of: newline) else {
                    buffer.removeAll(keepingCapacity: true)
                    continue
                }

                buffer.removeSubrange(..<range.upperBound)
                shouldDropPartialLine = false
            }

            while let range = buffer.firstRange(of: newline) {
                let lineData = buffer[..<range.lowerBound]
                try body(lineData)
                buffer.removeSubrange(..<range.upperBound)
            }
        }

        if !buffer.isEmpty {
            try body(buffer)
        }
    }

    private func aggregate(_ samples: [UsageSample]) -> [UsageAgent: [DailyUsage]] {
        var accumulators: [UsageDayKey: DailyAccumulator] = [:]

        for sample in samples {
            let day = calendar.startOfDay(for: sample.date)
            let key = UsageDayKey(agent: sample.agent, day: day)
            var accumulator = accumulators[key, default: DailyAccumulator(agent: sample.agent, day: day)]
            accumulator.add(sample)
            accumulators[key] = accumulator
        }

        let days = accumulators.values.map(\.dailyUsage)
        return Dictionary(grouping: days, by: \.agent)
    }

    private func parseJSONObject(_ line: String) -> [String: Any]? {
        guard let data = line.data(using: .utf8) else {
            return nil
        }

        return try? JSONSerialization.jsonObject(with: data) as? [String: Any]
    }

    private func parseDate(_ timestamp: String) -> Date? {
        fractionalISOFormatter.date(from: timestamp) ?? plainISOFormatter.date(from: timestamp)
    }

    private func tokenUsage(from object: [String: Any]) -> TokenUsage {
        TokenUsage(
            inputTokens: intValue(object["input_tokens"]),
            cachedInputTokens: intValue(object["cached_input_tokens"]),
            cacheCreationInputTokens: 0,
            cacheReadInputTokens: 0,
            outputTokens: intValue(object["output_tokens"]),
            reasoningOutputTokens: intValue(object["reasoning_output_tokens"]),
            totalTokens: intValue(object["total_tokens"])
        )
    }

    private func intValue(_ value: Any?) -> Int {
        if let value = value as? Int {
            return value
        }

        if let value = value as? Double {
            return Int(value)
        }

        if let value = value as? String {
            return Int(value) ?? 0
        }

        return 0
    }
}

private struct UsageLogFile {
    let url: URL
    let modifiedAt: Date
    let size: UInt64
}

private struct DailyAccumulator {
    let agent: UsageAgent
    let day: Date
    var usage = TokenUsage()
    var cost: Decimal = 0
    var modelTokens: [String: Int] = [:]

    mutating func add(_ sample: UsageSample) {
        usage.add(sample.usage)
        cost += sample.cost
        modelTokens[sample.model, default: 0] += sample.usage.displayTokens
    }

    var dailyUsage: DailyUsage {
        DailyUsage(
            day: day,
            agent: agent,
            usage: usage,
            cost: cost,
            topModel: modelTokens.max { $0.value < $1.value }?.key
        )
    }
}
