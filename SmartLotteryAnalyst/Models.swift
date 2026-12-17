import Foundation

enum LotteryKind: String, CaseIterable, Identifiable {
    case fc3d = "福彩3D"
    case pls = "排列三"
    case plw = "排列五"
    case ssq = "双色球"
    case dlt = "大乐透"
    case kl8 = "快乐8"

    var id: String { rawValue }
    var code: String {
        switch self {
        case .fc3d: return "sd"
        case .pls: return "pls"
        case .plw: return "plw"
        case .ssq: return "ssq"
        case .dlt: return "dlt"
        case .kl8: return "kl8"
        }
    }
    var dataURL: URL {
        URL(string: "https://raw.githubusercontent.com/terry2010/china-lottery-caipiao-data/main/data/\(code).json")!
    }
    var isDigitGame: Bool { self == .fc3d || self == .pls || self == .plw }
    var isThreeDigitGame: Bool { self == .fc3d || self == .pls }
    var zoneNames: [String] {
        switch self {
        case .fc3d: return ["百位", "十位", "个位"]
        case .pls: return ["百位", "十位", "个位"]
        case .plw: return ["万位", "千位", "百位", "十位", "个位"]
        case .ssq: return ["红球", "蓝球"]
        case .dlt: return ["前区", "后区"]
        case .kl8: return ["选十号码池"]
        }
    }
    var zoneRanges: [ClosedRange<Int>] {
        switch self {
        case .fc3d, .pls: return [0...9, 0...9, 0...9]
        case .plw: return [0...9, 0...9, 0...9, 0...9, 0...9]
        case .ssq: return [1...33, 1...16]
        case .dlt: return [1...35, 1...12]
        case .kl8: return [1...80]
        }
    }
    var zonePickCounts: [Int] {
        switch self {
        case .fc3d, .pls: return [1, 1, 1]
        case .plw: return [1, 1, 1, 1, 1]
        case .ssq: return [6, 1]
        case .dlt: return [5, 2]
        case .kl8: return [20]
        }
    }
}

enum PlayMode: String, CaseIterable, Identifiable {
    case direct = "直选"
    case group3 = "组三"
    case group6 = "组六"
    var id: String { rawValue }
}

enum DragMode: String, CaseIterable, Identifiable {
    case oneFive = "1胆5拖"
    case oneSix = "1胆6拖"
    case twoFive = "2胆5拖"
    case twoSix = "2胆6拖"
    var id: String { rawValue }
    var bankerCount: Int { self == .twoFive || self == .twoSix ? 2 : 1 }
    var dragCount: Int { self == .oneSix || self == .twoSix ? 6 : 5 }
}

struct Draw: Identifiable {
    let issue: String
    let date: String
    let front: [Int]
    let back: [Int]
    let digits: [Int]
    let isDigitGame: Bool

    var id: String { issue }
    var number: String {
        if isDigitGame { return digits.map(String.init).joined() }
        let first = front.map { String(format: "%02d", $0) }.joined(separator: " ")
        let second = back.map { String(format: "%02d", $0) }.joined(separator: " ")
        return second.isEmpty ? first : first + " + " + second
    }
    func zones(for kind: LotteryKind) -> [[Int]] {
        if kind.isDigitGame { return digits.map { [$0] } }
        if kind == .kl8 { return [front] }
        return [front, back]
    }
    var sum: Int { (front + back + digits).reduce(0, +) }
    var span: Int {
        let values = front + back + digits
        return (values.max() ?? 0) - (values.min() ?? 0)
    }
    var shape: String {
        guard isDigitGame else { return "" }
        switch Set(digits).count {
        case 1: return "豹子"
        case 2: return "组三"
        default: return "组六"
        }
    }
}

struct Candidate: Identifiable {
    let number: String
    let score: Double
    let reason: String
    var id: String { number }
}

struct PositionPick: Identifiable {
    let position: String
    let digits: [Int]
    var id: String { position }
}
