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

private final class OCRContinuationGate: @unchecked Sendable {
    private let lock = NSLock()
    private var hasResumed = false

    func resume(
        _ continuation: CheckedContinuation<String, Error>,
        with result: Result<String, Error>
    ) {
        lock.lock()
        defer { lock.unlock() }
        guard !hasResumed else { return }
        hasResumed = true
        continuation.resume(with: result)
    }
}

enum ImageTextRecognizer {
    static func recognize(in image: UIImage) async throws -> String {
        guard let cgImage = image.cgImage else {
            throw ImageTextRecognitionError.noImage
        }
        let orientation = image.cgImagePropertyOrientation

        return try await withCheckedThrowingContinuation { continuation in
            let gate = OCRContinuationGate()
            DispatchQueue.global(qos: .userInitiated).async {
                let request = VNRecognizeTextRequest { request, error in
                    if let error {
                        gate.resume(continuation, with: .failure(error))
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
                        gate.resume(continuation, with: .failure(ImageTextRecognitionError.noText))
                        return
                    }
                    gate.resume(continuation, with: .success(text))
                }
                request.recognitionLevel = .accurate
                request.usesLanguageCorrection = true
                request.recognitionLanguages = ["sv-SE", "en-US"]

                let handler = VNImageRequestHandler(cgImage: cgImage, orientation: orientation)
                do {
                    try handler.perform([request])
                } catch {
                    gate.resume(continuation, with: .failure(error))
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
