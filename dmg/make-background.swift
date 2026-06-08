import AppKit

func renderGrid(widthPt: Int, heightPt: Int, scale: Int, spacingPt: Int, to path: String) {
    let pxW = widthPt * scale
    let pxH = heightPt * scale
    guard let rep = NSBitmapImageRep(
        bitmapDataPlanes: nil,
        pixelsWide: pxW, pixelsHigh: pxH,
        bitsPerSample: 8, samplesPerPixel: 4,
        hasAlpha: true, isPlanar: false,
        colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0
    ) else { fatalError("rep") }

    NSGraphicsContext.saveGraphicsState()
    NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: rep)
    let ctx = NSGraphicsContext.current!.cgContext

    ctx.setFillColor(CGColor(red: 1, green: 1, blue: 1, alpha: 1))
    ctx.fill(CGRect(x: 0, y: 0, width: pxW, height: pxH))

    let line = CGColor(red: 0.901, green: 0.905, blue: 0.917, alpha: 1)
    ctx.setFillColor(line)
    let lineW = scale
    let step = spacingPt * scale
    var x = 0
    while x <= pxW {
        ctx.fill(CGRect(x: x, y: 0, width: lineW, height: pxH))
        x += step
    }
    var y = 0
    while y <= pxH {
        ctx.fill(CGRect(x: 0, y: y, width: pxW, height: lineW))
        y += step
    }

    NSGraphicsContext.restoreGraphicsState()

    guard let data = rep.representation(using: .png, properties: [:]) else { fatalError("png") }
    try! data.write(to: URL(fileURLWithPath: path))
}

let out = CommandLine.arguments.count > 1 ? CommandLine.arguments[1] : "."
renderGrid(widthPt: 660, heightPt: 400, scale: 1, spacingPt: 44, to: "\(out)/bg.png")
renderGrid(widthPt: 660, heightPt: 400, scale: 2, spacingPt: 44, to: "\(out)/bg@2x.png")
print("wrote \(out)/bg.png and \(out)/bg@2x.png")
