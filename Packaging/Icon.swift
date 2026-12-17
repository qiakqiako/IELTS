import CoreGraphics
import Foundation
import ImageIO
import UniformTypeIdentifiers

let colorSpace = CGColorSpace(name: CGColorSpace.sRGB)!
let context = CGContext(data: nil, width: 1024, height: 1024, bitsPerComponent: 8, bytesPerRow: 4096,
                        space: colorSpace, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!

func color(_ hex: Int, alpha: CGFloat = 1) -> CGColor {
    CGColor(srgbRed: CGFloat((hex >> 16) & 255) / 255,
            green: CGFloat((hex >> 8) & 255) / 255,
            blue: CGFloat(hex & 255) / 255,
            alpha: alpha)
}

func fill(_ rect: CGRect, rounded radius: CGFloat, with tone: CGColor) {
    context.addPath(CGPath(roundedRect: rect, cornerWidth: radius, cornerHeight: radius, transform: nil))
    context.setFillColor(tone)
    context.fillPath()
}

let bounds = CGRect(x: 102, y: 106, width: 820, height: 820)
let tile = CGPath(roundedRect: bounds, cornerWidth: 180, cornerHeight: 180, transform: nil)
context.saveGState()
context.setShadow(offset: CGSize(width: 0, height: -15), blur: 29, color: color(0x28141B, alpha: 0.34))
fill(bounds, rounded: 180, with: color(0xAD1934))
context.restoreGState()
context.saveGState()
context.addPath(tile)
context.clip()
let gradient = CGGradient(colorsSpace: colorSpace, colors: [color(0xCB2844), color(0x7D122A)] as CFArray,
                          locations: [0, 1])!
context.drawLinearGradient(gradient, start: CGPoint(x: 230, y: 900), end: CGPoint(x: 785, y: 116),
                           options: [.drawsBeforeStartLocation, .drawsAfterEndLocation])
context.restoreGState()

fill(CGRect(x: 251, y: 349, width: 252, height: 326), rounded: 35, with: color(0xF6DBE1))
fill(CGRect(x: 521, y: 349, width: 252, height: 326), rounded: 35, with: color(0xFFFBFA))

for (index, height) in [58, 100, 150].enumerated() {
    fill(CGRect(x: 306 + index * 51, y: 438, width: 35, height: height), rounded: 9, with: color(0xAD1934))
}
fill(CGRect(x: 301, y: 410, width: 152, height: 12), rounded: 6, with: color(0xAD1934))
for (index, width) in [144, 144, 96].enumerated() {
    fill(CGRect(x: 575, y: 568 - index * 55, width: width, height: 16), rounded: 8, with: color(0x252228))
}
fill(CGRect(x: 251, y: 287, width: 522, height: 20), rounded: 10, with: color(0xF2A5B2, alpha: 0.9))

let destinationURL = URL(fileURLWithPath: CommandLine.arguments[1])
let output = CGImageDestinationCreateWithURL(destinationURL as CFURL, UTType.png.identifier as CFString, 1, nil)!
CGImageDestinationAddImage(output, context.makeImage()!, nil)
precondition(CGImageDestinationFinalize(output))
