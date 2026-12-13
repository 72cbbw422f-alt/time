import AppKit
import CoreGraphics

let size = 1024
let colorSpace = CGColorSpaceCreateDeviceRGB()
guard let context = CGContext(
    data: nil,
    width: size,
    height: size,
    bitsPerComponent: 8,
    bytesPerRow: size * 4,
    space: colorSpace,
    bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
) else { fatalError("Could not create icon context") }

let full = CGRect(x: 0, y: 0, width: size, height: size)
context.setFillColor(NSColor(red: 0.91, green: 0.94, blue: 1.0, alpha: 1).cgColor)
context.fill(full)

func roundedRect(_ rect: CGRect, radius: CGFloat, color: NSColor) {
    let path = CGPath(roundedRect: rect, cornerWidth: radius, cornerHeight: radius, transform: nil)
    context.addPath(path)
    context.setFillColor(color.cgColor)
    context.fillPath()
}

roundedRect(CGRect(x: 155, y: 155, width: 714, height: 714), radius: 150,
            color: NSColor(red: 0.13, green: 0.39, blue: 0.96, alpha: 1))
roundedRect(CGRect(x: 255, y: 270, width: 514, height: 480), radius: 82,
            color: NSColor.white)
roundedRect(CGRect(x: 255, y: 620, width: 514, height: 130), radius: 65,
            color: NSColor(red: 0.83, green: 0.89, blue: 1, alpha: 1))

let dotColor = NSColor(red: 0.12, green: 0.40, blue: 0.96, alpha: 1).cgColor
for row in 0..<3 {
    for column in 0..<3 {
        let x = 355 + CGFloat(column) * 157
        let y = 365 + CGFloat(row) * 112
        context.setFillColor(dotColor)
        context.fillEllipse(in: CGRect(x: x, y: y, width: 62, height: 62))
    }
}
context.setFillColor(NSColor.white.cgColor)
context.fill(CGRect(x: 355, y: 670, width: 62, height: 22))
context.fill(CGRect(x: 512, y: 670, width: 62, height: 22))
context.fill(CGRect(x: 669, y: 670, width: 62, height: 22))

guard let image = context.makeImage() else { fatalError("Could not render icon") }
let bitmap = NSBitmapImageRep(cgImage: image)
guard let png = bitmap.representation(using: .png, properties: [:]) else {
    fatalError("Could not encode PNG")
}
let output = URL(fileURLWithPath: CommandLine.arguments[1])
try FileManager.default.createDirectory(at: output.deletingLastPathComponent(), withIntermediateDirectories: true)
try png.write(to: output)
