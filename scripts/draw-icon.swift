// Run from repository root on macOS: swift scripts/draw-icon.swift
import AppKit
let root = URL(fileURLWithPath: FileManager.default.currentDirectoryPath)
let folder = root.appendingPathComponent("build/FourGSwitch.iconset")
try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
func color(_ v: Int) -> CGColor {
    CGColor(srgbRed: CGFloat(v >> 16)/255, green: CGFloat(v >> 8 & 255)/255, blue: CGFloat(v & 255)/255, alpha: 1)
}
func render(_ pixels: Int) -> Data {
    let c = CGContext(data: nil, width: pixels, height: pixels, bitsPerComponent: 8, bytesPerRow: 0,
                      space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
    let scale = CGFloat(pixels)/1024
    c.scaleBy(x: scale, y: scale)
    func tile(_ rect: CGRect, _ r: CGFloat, _ colors: [Int], shadow: CGFloat = 0) {
        let path = CGPath(roundedRect: rect, cornerWidth: r, cornerHeight: r, transform: nil)
        c.saveGState()
        if shadow > 0 {
            c.setShadow(offset: CGSize(width: 0, height: -shadow*scale/2), blur: shadow*scale,
                        color: CGColor(gray: 0, alpha: 0.38))
            c.addPath(path); c.setFillColor(color(colors.last!)); c.fillPath()
            c.setShadow(offset: .zero, blur: 0, color: nil)
        }
        c.addPath(path); c.clip()
        let gradient = CGGradient(colorsSpace: nil, colors: colors.map(color) as CFArray, locations: nil)!
        c.drawLinearGradient(gradient, start: CGPoint(x: rect.midX - rect.width*0.22, y: rect.maxY),
                             end: CGPoint(x: rect.midX + rect.width*0.22, y: rect.minY),
                             options: [.drawsBeforeStartLocation,.drawsAfterEndLocation])
        c.restoreGState()
    }
    tile(CGRect(x: 100,y: 100,width: 824,height: 824),185,[0x218FFF,0x1756D8,0x092575],shadow: 28)
    for i in 0..<4 {
        tile(CGRect(x: 246+146*i,y: 516,width: 94,height: 102+66*i),47,[0xFFFFFF,0xDDF5FF],shadow: 8)
    }
    tile(CGRect(x: 234,y: 232,width: 556,height: 218),109,[0x57F7C4,0x05C988],shadow: 18)
    tile(CGRect(x: 589,y: 251,width: 180,height: 180),90,[0xFFFFFF,0xF1FAFF],shadow: 12)
    return NSBitmapImageRep(cgImage: c.makeImage()!).representation(using: .png, properties: [:])!
}
var ico = Data()
func word(_ v: Int) { ico.append(UInt8(v & 255)); ico.append(UInt8(v >> 8 & 255)) }
let sizes = [16,24,32,48,64,128,256]
word(0); word(1); word(sizes.count)
var images = Data()
for n in sizes {
    let data = render(n)
    word(n == 256 ? 0 : n*257); word(0); word(1); word(32)
    let offset = 6 + 16*sizes.count + images.count
    for v in [data.count,offset] { word(v); word(v >> 16) }
    images.append(data)
}
try (ico + images).write(to: root.appendingPathComponent("windows/app.ico"))
for n in [16,32,128,256,512] {
    for factor in [1,2] {
        let name = "icon_\(n)x\(n)" + (factor == 2 ? "@2x" : "") + ".png"
        let data = render(n*factor)
        try data.write(to: folder.appendingPathComponent(name))
        if n*factor == 1024 { try data.write(to: root.appendingPathComponent("assets/FourGSwitch.png")) }
    }
}
let tool = Process()
tool.executableURL = URL(fileURLWithPath: "/usr/bin/iconutil")
tool.arguments = ["-c","icns",folder.path,"-o","assets/FourGSwitch.icns"]
try tool.run()
tool.waitUntilExit()
exit(tool.terminationStatus)
