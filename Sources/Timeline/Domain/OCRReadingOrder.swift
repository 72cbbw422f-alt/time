import Foundation
import CoreGraphics

struct OCRTextRegion: Equatable {
    let text: String
    let minX: CGFloat
    let maxX: CGFloat
    let minY: CGFloat
    let maxY: CGFloat

    var midY: CGFloat { (minY + maxY) / 2 }
    var width: CGFloat { maxX - minX }
}

/// Conservative reading order for common one- and two-column event posters.
/// A column split is used only when the horizontal gap is clear and both
/// columns contain multiple observations. A clearly full-width heading is
/// kept first only when it is vertically separated above the column content.
enum OCRReadingOrder {
    static func orderedTexts(from regions: [OCRTextRegion]) -> [String] {
        guard regions.count > 1 else { return regions.map(\\.text) }

        let spanning = regions.filter { $0.width >= 0.65 }
        let body = regions.filter { $0.width < 0.65 }
        guard body.count > 1 else {
            return regions.sorted(by: topToBottom).map(\\.text)
        }

        let horizontal = body.sorted { $0.minX < $1.minX }
        var bestSplit: (index: Int, gap: CGFloat)?
        for index in 1..<horizontal.count {
            let leftEdge = horizontal[..<index].map(\\.maxX).max() ?? 0
            let rightEdge = horizontal[index...].map(\\.minX).min() ?? 1
            let gap = rightEdge - leftEdge
            guard index >= 2, horizontal.count - index >= 2, gap > 0.14 else { continue }
            if bestSplit == nil || gap > bestSplit!.gap {
                bestSplit = (index, gap)
            }
        }

        guard let split = bestSplit else {
            return regions.sorted(by: topToBottom).map(\\.text)
        }

        let left = horizontal[..<split.index].sorted(by: topToBottom)
        let right = horizontal[split.index...].sorted(by: topToBottom)

        if !spanning.isEmpty {
            // Only detach a full-width heading when it is clearly above every
            // column observation. Mid-poster section headings are ambiguous:
            // keep the conservative row-order fallback rather than guessing.
            let lowestHeaderEdge = spanning.map(\\.minY).min() ?? 0
            let highestBodyEdge = body.map(\\.maxY).max() ?? 1
            guard lowestHeaderEdge > highestBodyEdge else {
                return regions.sorted(by: topToBottom).map(\\.text)
            }
            return (spanning.sorted(by: topToBottom) + left + right).map(\\.text)
        }

        return (left + right).map(\\.text)
    }

    private static func topToBottom(_ lhs: OCRTextRegion, _ rhs: OCRTextRegion) -> Bool {
        if lhs.midY != rhs.midY { return lhs.midY > rhs.midY }
        return lhs.minX < rhs.minX
    }
}
