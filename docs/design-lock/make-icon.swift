// Genera el ícono de Labkia (ícono B1 del design lock, LBK-017): glifo de viento azul pastel sobre azul profundo.
// Opaco y a 1024 × 1024, como pide el App Store. El glifo es el mismo trazo que se eligió en las capturas
// (sin SF Symbols: su licencia no permite usarlos en íconos de app).
// Uso: swift docs/design-lock/make-icon.swift   → App/Assets.xcassets/AppIcon.appiconset/AppIcon.png
import CoreGraphics
import Foundation
import ImageIO
import UniformTypeIdentifiers

let size = 1024
let out = URL(fileURLWithPath: "App/Assets.xcassets/AppIcon.appiconset/AppIcon.png")

func color(_ hex: UInt32) -> CGColor {
    CGColor(srgbRed: CGFloat((hex >> 16) & 0xFF) / 255, green: CGFloat((hex >> 8) & 0xFF) / 255,
            blue: CGFloat(hex & 0xFF) / 255, alpha: 1)
}

guard let space = CGColorSpace(name: CGColorSpace.sRGB),
      let ctx = CGContext(data: nil, width: size, height: size, bitsPerComponent: 8, bytesPerRow: 0, space: space,
                          bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue) else { fatalError("sin contexto") }
ctx.setFillColor(color(0x0F2D52))
ctx.fill(CGRect(x: 0, y: 0, width: size, height: size))
// Mismas coordenadas que SwiftUI (y hacia abajo), para que el trazo sea idéntico al de las capturas.
ctx.translateBy(x: 0, y: CGFloat(size))
ctx.scaleBy(x: 1, y: -1)

// En las capturas el ícono mide 150 pt y el glifo 104 × 84 pt, centrado, con trazo de 9 pt.
let k = CGFloat(size) / 150
let w = 104 * k, h = 84 * k
let ox = (CGFloat(size) - w) / 2, oy = (CGFloat(size) - h) / 2
func p(_ x: CGFloat, _ y: CGFloat) -> CGPoint { CGPoint(x: ox + x * w, y: oy + y * h) }
func rad(_ degrees: CGFloat) -> CGFloat { degrees * .pi / 180 }

let path = CGMutablePath()
path.move(to: p(0, 0.28))
path.addLine(to: p(0.7, 0.28))
path.addArc(center: p(0.7, 0.14), radius: h * 0.14, startAngle: rad(90), endAngle: rad(-165), clockwise: true)
path.move(to: p(0.12, 0.55))
path.addLine(to: p(0.96, 0.55))
path.move(to: p(0.04, 0.82))
path.addLine(to: p(0.55, 0.82))
path.addArc(center: p(0.55, 0.96), radius: h * 0.14, startAngle: rad(-90), endAngle: rad(165), clockwise: false)

ctx.addPath(path)
ctx.setStrokeColor(color(0xB9D8F2))
ctx.setLineWidth(9 * k)
ctx.setLineCap(.round)
ctx.setLineJoin(.round)
ctx.strokePath()

guard let image = ctx.makeImage(),
      let dest = CGImageDestinationCreateWithURL(out as CFURL, UTType.png.identifier as CFString, 1, nil) else {
    fatalError("no se pudo escribir \(out.path)")
}
CGImageDestinationAddImage(dest, image, nil)
guard CGImageDestinationFinalize(dest) else { fatalError("no se pudo escribir \(out.path)") }
print("escrito \(out.path)")
