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
                let regions = observations.compactMap { observation -> OCRTextRegion? in
                    guard let text = observation.topCandidates(1).first?.string else { return nil }
                    let box = observation.boundingBox
                    return OCRTextRegion(
                        text: text,
                        minX: box.minX,
                        maxX: box.maxX,
                        minY: box.minY,
                        maxY: box.maxY
                    )
                }
                let lines = OCRReadingOrder.orderedTexts(from: regions)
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
