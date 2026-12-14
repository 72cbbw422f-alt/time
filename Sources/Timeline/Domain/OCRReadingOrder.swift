import Foundation
import CoreGraphics

struct OCRTextRegion: Equatable {
    let text: String
    let minX: CGFloat
    let maxX: CGFloat
    let minY: CGFloat
    let maxY: CGFloat

    var midY: CGFloat { (minY + maxY) / 2 }
}

/// Conservative reading order for common one- and two-column event posters.
/// A column split is used only when the horizontal gap is clear and both
/// columns contain multiple observations; otherwise the original row order
/// is retained to avoid inventing columns from ordinary indentation.
enum OCRReadingOrder {
    static func orderedTexts(from regions: [OCRTextRegion]) -> [String] {
        guard regions.count > 1 else { return regions.map(\\.text) }

        let horizontal = regions.sorted { $0.minX < $1.minX }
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

        if let split = bestSplit {
            let left = horizontal[..<split.index].sorted(by: topToBottom)
            let right = horizontal[split.index...].sorted(by: topToBottom)
            return (left + right).map(\\.text)
        }

        return regions.sorted(by: topToBottom).map(\\.text)
    }

    private static func topToBottom(_ lhs: OCRTextRegion, _ rhs: OCRTextRegion) -> Bool {
        if lhs.midY != rhs.midY { return lhs.midY > rhs.midY }
        return lhs.minX < rhs.minX
    }
}
