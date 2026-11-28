import Foundation
import CoreGraphics

let args = CommandLine.arguments
guard args.count >= 3 else {
    fputs("usage: render_pdf <input.pdf> <output.pbm> [dpiX] [dpiY] [targetW] [targetH]\n", stderr)
    exit(2)
}

let inputPath = args[1]
let outputPath = args[2]
let dpiX = args.count > 3 ? Int(args[3]) ?? 1200 : 1200
let dpiY = args.count > 4 ? Int(args[4]) ?? 600 : 600
let targetW = args.count > 5 ? Int(args[5]) ?? 0 : 0
let targetH = args.count > 6 ? Int(args[6]) ?? 0 : 0

guard let doc = CGPDFDocument(URL(fileURLWithPath: inputPath) as CFURL) else {
    fputs("cannot open PDF: \(inputPath)\n", stderr)
    exit(1)
}

var out = Data()

for pageNo in 1...doc.numberOfPages {
    guard let page = doc.page(at: pageNo) else { continue }
    let box = page.getBoxRect(.mediaBox)
    // PDF points (1 pt = 1/72 inch). drawPDFPage renders in these units,
    // so the scale factor to pixels must be computed against POINTS, not pixels.
    let pdfW = Double(box.width)
    let pdfH = Double(box.height)
    let outW = targetW > 0 ? targetW : max(1, Int((pdfW / 72.0 * Double(dpiX)).rounded()))
    let outH = targetH > 0 ? targetH : max(1, Int((pdfH / 72.0 * Double(dpiY)).rounded()))
    let bytesPerRow = (outW + 7) / 8

    let scale = min(Double(outW) / pdfW, Double(outH) / pdfH)
    let drawW = pdfW * scale
    let drawH = pdfH * scale
    let offX = (Double(outW) - drawW) / 2.0
    let offY = (Double(outH) - drawH) / 2.0

    var raw = [UInt8](repeating: 0xff, count: outW * outH)
    raw.withUnsafeMutableBytes { buf in
        guard let base = buf.baseAddress else { return }
        guard let ctx = CGContext(data: base,
                                  width: outW,
                                  height: outH,
                                  bitsPerComponent: 8,
                                  bytesPerRow: outW,
                                  space: CGColorSpaceCreateDeviceGray(),
                                  bitmapInfo: CGImageAlphaInfo.none.rawValue) else { return }
        ctx.setFillColor(gray: 1.0, alpha: 1.0)
        ctx.fill(CGRect(x: 0, y: 0, width: outW, height: outH))

        // CGContext bitmap origin is bottom-left; row 0 in memory is the
        // image's TOP row. drawPDFPage already places the page correctly,
        // so no Y-flip is needed. Just center + scale to the target paper.
        ctx.translateBy(x: offX, y: offY)
        ctx.scaleBy(x: scale, y: scale)
        ctx.drawPDFPage(page)
        ctx.flush()
    }

    var packed = [UInt8](repeating: 0, count: bytesPerRow * outH)
    for y in 0..<outH {
        for x in 0..<outW {
            let v = raw[y * outW + x]
            if v < 128 {
                packed[y * bytesPerRow + (x >> 3)] |= UInt8(0x80 >> (x & 7))
            }
        }
    }

    out.append(contentsOf: Array("P4\n\(outW) \(outH)\n".utf8))
    out.append(contentsOf: packed)
    fputs("page \(pageNo): \(Int(pdfW))pt x \(Int(pdfH))pt -> \(outW)x\(outH) scale=\(String(format: "%.3f", scale))\n", stderr)
}

do {
    try out.write(to: URL(fileURLWithPath: outputPath))
} catch {
    fputs("write failed: \(error)\n", stderr)
    exit(1)
}
