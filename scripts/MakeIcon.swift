import AppKit

guard let outputPath = CommandLine.arguments.dropFirst().first else {
    fputs("Usage: swift MakeIcon.swift <output.png>\n", stderr)
    exit(EXIT_FAILURE)
}

let size = 1024
let space = CGColorSpace(name: CGColorSpace.sRGB)!
let context = CGContext(data: nil, width: size, height: size, bitsPerComponent: 8,
                        bytesPerRow: size * 4, space: space,
                        bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!

let tile = CGRect(x: 71, y: 71, width: 882, height: 882)
context.addPath(CGPath(roundedRect: tile, cornerWidth: 205, cornerHeight: 205, transform: nil))
context.clip()
let palette = [
    CGColor(srgbRed: 0.12, green: 0.59, blue: 0.69, alpha: 1),
    CGColor(srgbRed: 0.045, green: 0.20, blue: 0.37, alpha: 1)
]
let gradient = CGGradient(colorsSpace: space, colors: palette as CFArray, locations: [0, 1])!
context.drawLinearGradient(gradient, start: CGPoint(x: 185, y: 940),
                           end: CGPoint(x: 847, y: 82), options: [.drawsBeforeStartLocation, .drawsAfterEndLocation])

let white = CGColor(srgbRed: 0.96, green: 0.99, blue: 1, alpha: 1)
context.setStrokeColor(white)
context.setLineWidth(50)
context.setLineCap(.round)
context.move(to: CGPoint(x: 282, y: 459))
context.addLine(to: CGPoint(x: 282, y: 526))
context.addCurve(to: CGPoint(x: 512, y: 753),
                 control1: CGPoint(x: 282, y: 651), control2: CGPoint(x: 385, y: 753))
context.addCurve(to: CGPoint(x: 742, y: 526),
                 control1: CGPoint(x: 639, y: 753), control2: CGPoint(x: 742, y: 651))
context.addLine(to: CGPoint(x: 742, y: 459))
context.strokePath()

context.setFillColor(white)
for x in [253, 659] {
    let ear = CGRect(x: x, y: 307, width: 112, height: 195)
    context.addPath(CGPath(roundedRect: ear, cornerWidth: 47, cornerHeight: 47, transform: nil))
    context.fillPath()
}

context.setStrokeColor(CGColor(srgbRed: 0.62, green: 0.94, blue: 0.90, alpha: 1))
context.setLineWidth(24)
for (x, halfHeight) in [(447, 26), (512, 60), (577, 26)] {
    context.move(to: CGPoint(x: x, y: 405 - halfHeight))
    context.addLine(to: CGPoint(x: x, y: 405 + halfHeight))
}
context.strokePath()

let png = NSBitmapImageRep(cgImage: context.makeImage()!).representation(using: .png, properties: [:])!
try png.write(to: URL(fileURLWithPath: outputPath))
