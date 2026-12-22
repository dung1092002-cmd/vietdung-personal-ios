import Foundation

struct NoteAlignment {
    struct Match: Equatable {
        let expected: Int
        let played: Int
    }

    struct Result: Equatable {
        let matched: [Match]
        let missing: [Int]
        let extra: [Int]

        var denominator: Int { matched.count + missing.count + extra.count }
    }

    static func melody(expected: [UInt8], played: [UInt8]) -> Result? {
        guard !expected.isEmpty, expected.count <= 512, played.count <= 512,
              expected.allSatisfy({ $0 < 128 }), played.allSatisfy({ $0 < 128 })
        else { return nil }

        let width = played.count + 1
        var lengths = [Int](repeating: 0, count: (expected.count + 1) * width)
        for i in expected.indices.reversed() {
            for j in played.indices.reversed() {
                let here = i * width + j
                lengths[here] = expected[i] == played[j]
                    ? 1 + lengths[here + width + 1]
                    : max(lengths[here + width], lengths[here + 1])
            }
        }

        var i = 0
        var j = 0
        var matched: [Match] = []
        var missing: [Int] = []
        var extra: [Int] = []

        while i < expected.count && j < played.count {
            if expected[i] == played[j] {
                matched.append(Match(expected: i, played: j))
                i += 1
                j += 1
            } else if lengths[(i + 1) * width + j] > lengths[i * width + j + 1] {
                missing.append(i)
                i += 1
            } else {
                extra.append(j)
                j += 1
            }
        }
        missing.append(contentsOf: i..<expected.count)
        extra.append(contentsOf: j..<played.count)
        return Result(matched: matched, missing: missing, extra: extra)
    }
}
