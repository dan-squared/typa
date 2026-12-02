import Foundation

enum PracticeContentLibrary {
    static let fallbackWords = [
        "the", "be", "to", "of", "and", "a", "in", "that", "have", "it",
        "for", "not", "on", "with", "as", "you", "do", "at", "this", "but"
    ]

    static let codeWords: [String] = [
        "func", "struct", "class", "actor", "await", "async", "guard", "switch",
        "return", "throws", "result", "state", "render", "layout", "cursor", "target",
        "option", "config", "profile", "module", "import", "public", "private", "static",
        "const", "let", "var", "value", "index", "array", "queue", "cache",
        "model", "screen", "button", "window", "event", "update", "branch", "commit"
    ]

    static func diversifiedTestWords(
        from words: [String],
        count: Int,
        fallbackWords: [String] = PracticeContentLibrary.fallbackWords
    ) -> [String] {
        let uniqueWords = uniqueOrderedWords(from: words)
        guard !uniqueWords.isEmpty else {
            return fallbackWords
        }
        guard count > 0 else { return uniqueWords }

        // Precompute rank weights once (O(N)) instead of rescanning up to 25,000 words per output word.
        let n = uniqueWords.count
        let recentLimit = min(8, max(2, n / 4))
        var rankWeights = [Double](repeating: 0, count: n)
        for i in 0..<n {
            rankWeights[i] = 1.0 / sqrt(Double(i + 1))
        }

        var generator = SystemRandomNumberGenerator()
        var prepared: [String] = []
        prepared.reserveCapacity(count)

        var usageCount = [Int](repeating: 0, count: n)
        var recentIndices: [Int] = []
        var recentIndexSet: Set<Int> = []
        var currentTierIndices: [Int] = Array(0..<n)
        var currentTier = 0

        while prepared.count < count {
            if currentTierIndices.isEmpty {
                currentTier += 1
                currentTierIndices = (0..<n).filter { usageCount[$0] == currentTier }
                if currentTierIndices.isEmpty {
                    currentTierIndices = Array(0..<n)
                }
            }

            // Sample up to 32 random candidates from currentTierIndices to avoid O(N) per word
            let poolCount = currentTierIndices.count
            let sampleCap = min(poolCount, 64)
            var totalWeight = 0.0
            var sampled: [(tierPos: Int, wordIdx: Int, cumWeight: Double)] = []
            sampled.reserveCapacity(sampleCap)

            if poolCount <= 128 {
                for (pos, wordIdx) in currentTierIndices.enumerated() {
                    let penalty = recentIndexSet.contains(wordIdx) ? 0.12 : 1.0
                    let w = rankWeights[wordIdx] * penalty
                    totalWeight += w
                    sampled.append((pos, wordIdx, totalWeight))
                }
            } else {
                for _ in 0..<sampleCap {
                    let pos = Int.random(in: 0..<poolCount, using: &generator)
                    let wordIdx = currentTierIndices[pos]
                    let penalty = recentIndexSet.contains(wordIdx) ? 0.12 : 1.0
                    let w = rankWeights[wordIdx] * penalty
                    totalWeight += w
                    sampled.append((pos, wordIdx, totalWeight))
                }
            }

            let chosen: (tierPos: Int, wordIdx: Int)
            if totalWeight > 0 {
                let threshold = Double.random(in: 0..<totalWeight, using: &generator)
                let match = sampled.first(where: { threshold < $0.cumWeight }) ?? sampled[sampled.count - 1]
                chosen = (match.tierPos, match.wordIdx)
            } else {
                chosen = (0, currentTierIndices[0])
            }

            let wordIdx = chosen.wordIdx
            prepared.append(uniqueWords[wordIdx])
            usageCount[wordIdx] += 1

            // Remove used index from currentTierIndices in O(1) swap-remove
            let lastPos = currentTierIndices.count - 1
            if chosen.tierPos != lastPos {
                currentTierIndices[chosen.tierPos] = currentTierIndices[lastPos]
            }
            currentTierIndices.removeLast()

            recentIndices.append(wordIdx)
            recentIndexSet.insert(wordIdx)
            if recentIndices.count > recentLimit {
                let evicted = recentIndices.removeFirst()
                recentIndexSet.remove(evicted)
            }
        }

        return prepared
    }

    private static func uniqueOrderedWords(from words: [String]) -> [String] {
        var seen: Set<String> = []
        var ordered: [String] = []
        ordered.reserveCapacity(words.count)

        for word in words where !word.isEmpty {
            guard seen.insert(word).inserted else { continue }
            ordered.append(word)
        }

        return ordered
    }
}
