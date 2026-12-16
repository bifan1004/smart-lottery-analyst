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
            request.timeoutInterval = 20
            request.setValue("application/json", forHTTPHeaderField: "Accept")
            let (data, response) = try await URLSession.shared.data(for: request)
            if let http = response as? HTTPURLResponse, !(200...299).contains(http.statusCode) {
                throw URLError(.badServerResponse)
            }
            draws = try Self.parse(data).sorted { $0.issue > $1.issue }
            calculate()
        } catch {
            self.error = "数据更新失败：\(error.localizedDescription)。请稍后重试。"
        }
    }

    private static func parse(_ data: Data) throws -> [Draw] {
        let root = try JSONSerialization.jsonObject(with: data)
        guard let object = root as? [String: Any],
              let rows = object["data"] as? [[String: Any]] else {
            throw URLError(.cannotParseResponse)
        }
        return rows.compactMap { row in
            guard let issue = row["issue"] as? String,
                  let date = row["date"] as? String,
                  let raw = row["numbers"] else { return nil }
            let numberString: String
            if let s = raw as? String { numberString = s }
            else if let nums = raw as? [Any] { numberString = nums.map { "\($0)" }.joined() }
            else { numberString = "\(raw)" }
            let digits = numberString.filter(\.isNumber).compactMap { Int(String($0)) }
            guard digits.count >= 3 else { return nil }
            return Draw(issue: issue, date: date, digits: Array(digits.suffix(3)))
        }
    }

    func recalculate() { calculate() }

    private func calculate() {
        let sample = recent100
        guard !sample.isEmpty else {
            candidates = []; positionPicks = []; bankerDigits = []; dragDigits = []
            return
        }

        var positional = Array(repeating: Array(repeating: 0.0, count: 10), count: 3)
        var overall = Array(repeating: 0.0, count: 10)
        var shapeCounts: [String: Double] = ["组三": 0, "组六": 0, "豹子": 0]

        for (age, draw) in sample.enumerated() {
            let weight = max(0.30, 1.0 - Double(age) * 0.007)
            for p in 0..<3 {
                positional[p][draw.digits[p]] += weight
                overall[draw.digits[p]] += weight
            }
            shapeCounts[draw.shape, default: 0] += weight
        }

        positionPicks = ["百位", "十位", "个位"].enumerated().map { index, name in
            let ranked = (0...9).sorted {
                positional[index][$0] == positional[index][$1] ? $0 < $1 :
                    positional[index][$0] > positional[index][$1]
            }
            return PositionPick(position: name, digits: Array(ranked.prefix(5)))
        }

        let maxPos = positional.map { max($0.max() ?? 1, 1) }
        let maxOverall = max(overall.max() ?? 1, 1)
        let maxShape = max(shapeCounts.values.max() ?? 1, 1)

        var all: [Candidate] = []
        for value in 0...999 {
            let text = String(format: "%03d", value)
            let ds = text.compactMap { Int(String($0)) }
            let uniqueCount = Set(ds).count
            let shape = uniqueCount == 1 ? "豹子" : (uniqueCount == 2 ? "组三" : "组六")
            if playMode == .group3 && shape != "组三" { continue }
            if playMode == .group6 && shape != "组六" { continue }

            var score = 0.0
            for p in 0..<3 {
                score += positional[p][ds[p]] / maxPos[p] * 20
            }
            score += ds.reduce(0.0) { $0 + overall[$1] / maxOverall } * 3
            score += (shapeCounts[shape] ?? 0) / maxShape * 8

            let sum = ds.reduce(0, +)
            let span = (ds.max() ?? 0) - (ds.min() ?? 0)
            if (6...21).contains(sum) { score += 2 }
            if (2...8).contains(span) { score += 2 }
            let reason = "\(shape) · 和值\(sum) · 跨度\(span) · 近\(sample.count)期加权统计"
            all.append(Candidate(number: text, score: score, reason: reason))
        }
        candidates = all.sorted {
            $0.score == $1.score ? $0.number < $1.number : $0.score > $1.score
        }.prefix(100).map { $0 }

        let digitRanking = (0...9).sorted {
            overall[$0] == overall[$1] ? $0 < $1 : overall[$0] > overall[$1]
        }
        bankerDigits = Array(digitRanking.prefix(dragMode.bankerCount))
        dragDigits = Array(digitRanking.dropFirst(dragMode.bankerCount).prefix(dragMode.dragCount))
    }
}
