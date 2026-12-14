import Foundation
import ImageIO
import UIKit
import Vision

enum ImageTextRecognitionError: LocalizedError {
    case noImage
    case noText

    var errorDescription: String? {
        switch self {
        case .noImage: return "Bilden kunde inte läsas."
        case .noText: return "Ingen läsbar text hittades i bilden."
        }
    }
}

enum ImageTextRecognizer {
    static func recognize(in image: UIImage) async throws -> String {
        guard let cgImage = image.cgImage else {
            throw ImageTextRecognitionError.noImage
        }

        return try await withCheckedThrowingContinuation { continuation in
            let request = VNRecognizeTextRequest { request, error in
                if let error {
                    continuation.resume(throwing: error)
                    return
                }

                let observations = (request.results as? [VNRecognizedTextObservation]) ?? []
                // Vision's result array is not a documented reading-order contract.
                // Order by normalized geometry: top-to-bottom, then left-to-right
                // for observations on approximately the same text row. This is a
                // conservative single-column reading order; multi-column grouping
                // remains a separate, layout-aware problem.
                let orderedObservations = observations.sorted { lhs, rhs in
                    let left = lhs.boundingBox
                    let right = rhs.boundingBox
                    let verticalOverlap = min(left.maxY, right.maxY) - max(left.minY, right.minY)
                    let minimumHeight = min(left.height, right.height)
                    let sameRow = verticalOverlap > minimumHeight * 0.35
                    if sameRow {
                        return left.minX < right.minX
                    }
                    if abs(left.midY - right.midY) > minimumHeight * 0.35 {
                        return left.midY > right.midY
                    }
                    return left.minX < right.minX
                }
                let lines = orderedObservations.compactMap { $0.topCandidates(1).first?.string }
                let text = lines.joined(separator: "\n")
                    .trimmingCharacters(in: .whitespacesAndNewlines)

                guard !text.isEmpty else {
                    continuation.resume(throwing: ImageTextRecognitionError.noText)
                    return
                }
                continuation.resume(returning: text)
            }
            request.recognitionLevel = .accurate
            request.usesLanguageCorrection = true
            request.recognitionLanguages = ["sv-SE", "en-US"]

            let handler = VNImageRequestHandler(cgImage: cgImage, orientation: image.cgImagePropertyOrientation)
            DispatchQueue.global(qos: .userInitiated).async {
                do {
                    try handler.perform([request])
                } catch {
                    continuation.resume(throwing: error)
                }
            }
        }
    }
}

private extension UIImage {
    var cgImagePropertyOrientation: CGImagePropertyOrientation {
        switch imageOrientation {
        case .up: return .up
        case .down: return .down
        case .left: return .left
        case .right: return .right
        case .upMirrored: return .upMirrored
        case .downMirrored: return .downMirrored
        case .leftMirrored: return .leftMirrored
        case .rightMirrored: return .rightMirrored
        @unknown default: return .up
        }
    }
}
