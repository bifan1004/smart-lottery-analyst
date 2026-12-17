import Foundation
import Combine

@MainActor
final class LotteryStore: ObservableObject {
    @Published var kind: LotteryKind = .fc3d
    @Published var playMode: PlayMode = .direct
    @Published var dragMode: DragMode = .oneFive
    @Published var loading = false
    @Published var error: String?
    @Published private(set) var draws: [Draw] = []
    @Published private(set) var candidates: [Candidate] = []
    @Published private(set) var positionPicks: [PositionPick] = []
    @Published private(set) var zoneRankings: [[Int]] = []
    @Published private(set) var bankerDigits: [Int] = []
    @Published private(set) var dragDigits: [Int] = []

    var latest: Draw? { draws.first }
    var recent100: [Draw] { Array(draws.prefix(100)) }

    func load() async {
        loading = true
        error = nil
        defer { loading = false }
        do {
            var request = URLRequest(url: kind.dataURL)
            request.timeoutInterval = 25
            request.setValue("application/json", forHTTPHeaderField: "Accept")
            request.setValue("SmartLotteryAnalyst/1.0", forHTTPHeaderField: "User-Agent")
            let (data, response) = try await URLSession.shared.data(for: request)
            if let http = response as? HTTPURLResponse, !(200...299).contains(http.statusCode) {
                throw URLError(.badServerResponse)
            }
            let parsed = try Self.parse(data, kind: kind)
            guard !parsed.isEmpty else { throw URLError(.cannotParseResponse) }
            draws = parsed.sorted { $0.issue > $1.issue }
            calculate()
        } catch {
            self.error = "数据更新失败：\(error.localizedDescription)。请检查网络后重试。"
        }
    }

    private static func intArray(_ raw: Any?) -> [Int] {
        if let values = raw as? [Any] {
            return values.compactMap {
                if let n = $0 as? Int { return n }
                if let s = $0 as? String { return Int(s) }
                return nil
            }
        }
        if let value = raw as? String {
            return value.split(whereSeparator: { !$0.isNumber }).compactMap { Int($0) }
        }
        return []
    }

    private static func parse(_ data: Data, kind: LotteryKind) throws -> [Draw] {
        let root = try JSONSerialization.jsonObject(with: data)
        guard let object = root as? [String: Any],
              let rows = object["data"] as? [[String: Any]] else {
            throw URLError(.cannotParseResponse)
        }
        return rows.compactMap { row in
            guard let issue = row["issue"] as? String,
                  let date = row["date"] as? String else { return nil }

            let rawNumbers = row["numbers"]
            var front = intArray(row["front"])
            var back = intArray(row["back"])
            var digits: [Int] = []

            if kind.isDigitGame {
                if let values = rawNumbers as? [Any] {
                    digits = values.compactMap {
                        if let n = $0 as? Int { return n }
                        if let s = $0 as? String { return Int(s) }
                        return nil
                    }
                } else if let string = rawNumbers as? String {
                    digits = string.filter(\.isNumber).compactMap { Int(String($0)) }
                }
                if digits.isEmpty {
                    digits = intArray(row["number"])
                }
                guard digits.count >= 3 else { return nil }
                digits = Array(digits.suffix(3))
            } else if kind == .kl8 {
                front = intArray(rawNumbers)
                guard front.count == 20 else { return nil }
            } else {
                guard !front.isEmpty, !back.isEmpty else { return nil }
            }

            return Draw(issue: issue, date: date, front: front, back: back,
                        digits: digits, isDigitGame: kind.isDigitGame)
        }
    }

    func recalculate() { calculate() }

    private func calculate() {
        let sample = recent100
        guard !sample.isEmpty else {
            candidates = []
            positionPicks = []
            zoneRankings = []
            bankerDigits = []
            dragDigits = []
            return
        }

        var counts = kind.zoneRanges.map { Array(repeating: 0.0, count: $0.count) }
        for (age, draw) in sample.enumerated() {
            let weight = max(0.25, 1.0 - Double(age) * 0.0075)
            for (zoneIndex, values) in draw.zones(for: kind).enumerated() where zoneIndex < counts.count {
                let lower = kind.zoneRanges[zoneIndex].lowerBound
                for value in values {
                    let index = value - lower
                    if counts[zoneIndex].indices.contains(index) {
                        counts[zoneIndex][index] += weight
                    }
                }
            }
        }

        zoneRankings = counts.enumerated().map { index, values in
            let range = kind.zoneRanges[index]
            return values.indices.sorted {
                values[$0] == values[$1] ? $0 < $1 : values[$0] > values[$1]
            }.map { $0 + range.lowerBound }
        }

        if kind.isDigitGame {
            let names = kind.zoneNames
            positionPicks = zoneRankings.enumerated().map { index, values in
                PositionPick(position: names[index], digits: Array(values.prefix(5)))
            }
            if kind.isThreeDigitGame {
                let combined = (0...9).sorted { a, b in
                    let ca = counts.reduce(0.0) { total, zone in total + zone[a] }
                    let cb = counts.reduce(0.0) { total, zone in total + zone[b] }
                    return ca == cb ? a < b : ca > cb
                }
                bankerDigits = Array(combined.prefix(dragMode.bankerCount))
                dragDigits = Array(combined.dropFirst(dragMode.bankerCount).prefix(dragMode.dragCount))
                calculateDigitCandidates(counts: counts, sampleCount: sample.count)
            } else {
                bankerDigits = []
                dragDigits = []
                calculateFiveDigitCandidates(counts: counts, sampleCount: sample.count)
            }
        } else {
            positionPicks = []
            bankerDigits = []
            dragDigits = []
            calculateZoneCombinations()
        }
    }

    private func calculateDigitCandidates(counts: [[Double]], sampleCount: Int) {
        let maxima = counts.map { max($0.max() ?? 1, 1) }
        var all: [Candidate] = []
        for value in 0...999 {
            let text = String(format: "%03d", value)
            let digits = text.compactMap { Int(String($0)) }
            let unique = Set(digits).count
            let shape = unique == 1 ? "豹子" : (unique == 2 ? "组三" : "组六")
            if playMode == .group3 && shape != "组三" { continue }
            if playMode == .group6 && shape != "组六" { continue }
            var score = 0.0
            for position in 0..<3 {
                score += counts[position][digits[position]] / maxima[position] * 30
            }
            let sum = digits.reduce(0, +)
            let span = (digits.max() ?? 0) - (digits.min() ?? 0)
            if (6...21).contains(sum) { score += 2 }
            if (2...8).contains(span) { score += 2 }
            all.append(Candidate(number: text, score: score,
                                 reason: "\(shape) · 和值\(sum) · 跨度\(span) · 近\(sampleCount)期"))
        }
        candidates = Array(all.sorted {
            $0.score == $1.score ? $0.number < $1.number : $0.score > $1.score
        }.prefix(10))
    }

    private func calculateFiveDigitCandidates(counts: [[Double]], sampleCount: Int) {
        let maxima = counts.map { max($0.max() ?? 1, 1) }
        var ranked: [(digits: [Int], score: Double)] = []
        func build(_ position: Int, _ digits: [Int], _ score: Double) {
            if position == counts.count {
                ranked.append((digits, score))
                return
            }
            for digit in 0...9 {
                let nextScore = score + counts[position][digit] / maxima[position] * 20
                build(position + 1, digits + [digit], nextScore)
            }
        }
        build(0, [], 0)
        candidates = ranked.sorted {
            $0.score == $1.score
                ? $0.digits.lexicographicallyPrecedes($1.digits)
                : $0.score > $1.score
        }.prefix(10).map { item in
            Candidate(number: item.digits.map(String.init).joined(),
                      score: item.score,
                      reason: "排列五五个位置分别按近\\(sampleCount)期加权频率评分")
        }
    }

    private func calculateZoneCombinations() {
        candidates = (0..<10).map { index in
            var parts: [String] = []
            for zone in zoneRankings.indices {
                let ranked = zoneRankings[zone]
                let count = kind.zonePickCounts[zone]
                let range = kind.zoneRanges[zone]
                let maxStart = max(ranked.count - count, 0)
                let start = maxStart == 0 ? 0 : (index * 2 + zone) % (maxStart + 1)
                let selected = Array(ranked.dropFirst(start).prefix(count)).sorted()
                let formatted = selected.map { range.upperBound > 9 ? String(format: "%02d", $0) : String($0) }
                parts.append(formatted.joined(separator: " "))
            }
            return Candidate(number: parts.joined(separator: "  +  "),
                             score: Double(100 - index * 3),
                             reason: "按近\(recent100.count)期分区频率生成的参考组合")
        }
    }
}
