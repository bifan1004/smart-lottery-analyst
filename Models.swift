import Foundation

enum LotteryKind: String, CaseIterable, Identifiable {
    case fc3d = "福彩3D"
    case pls = "排列三"
    var id: String { rawValue }
    var dataURL: URL {
        let file = self == .fc3d ? "sd.json" : "pls.json"
        return URL(string: "https://raw.githubusercontent.com/terry2010/china-lottery-caipiao-data/main/data/\(file)")!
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
    let digits: [Int]
    var id: String { issue }
    var number: String { digits.map(String.init).joined() }
    var sum: Int { digits.reduce(0, +) }
    var span: Int { (digits.max() ?? 0) - (digits.min() ?? 0) }
    var shape: String {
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
