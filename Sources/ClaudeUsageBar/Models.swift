import Foundation

struct BlocksResponse: Decodable {
    let blocks: [Block]
}

struct Block: Decodable {
    let id: String
    let startTime: Date
    let endTime: Date
    let actualEndTime: Date?
    let isActive: Bool
    let isGap: Bool
    let entries: Int
    let totalTokens: Int
    let costUSD: Double
    let models: [String]
}

struct WeeklyResponse: Decodable {
    let weekly: [WeeklyEntry]
    let totals: Totals?
}

struct WeeklyEntry: Decodable {
    let week: String           // e.g. "2026-W20" or "2026-05-11"
    let totalTokens: Int?
    let totalCost: Double?

    enum CodingKeys: String, CodingKey {
        case week, totalTokens, totalCost
        case inputTokens, outputTokens
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        self.week = (try? c.decode(String.self, forKey: .week)) ?? ""
        self.totalTokens = try? c.decode(Int.self, forKey: .totalTokens)
        self.totalCost = try? c.decode(Double.self, forKey: .totalCost)
    }
}

struct Totals: Decodable {
    let totalCost: Double?
    let totalTokens: Int?
}

enum CCUsageDecoder {
    static func makeJSONDecoder() -> JSONDecoder {
        let d = JSONDecoder()
        let iso = ISO8601DateFormatter()
        iso.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        let isoNoFrac = ISO8601DateFormatter()
        isoNoFrac.formatOptions = [.withInternetDateTime]
        d.dateDecodingStrategy = .custom { decoder in
            let container = try decoder.singleValueContainer()
            let s = try container.decode(String.self)
            if let date = iso.date(from: s) ?? isoNoFrac.date(from: s) {
                return date
            }
            throw DecodingError.dataCorruptedError(in: container, debugDescription: "Bad date: \(s)")
        }
        return d
    }
}
