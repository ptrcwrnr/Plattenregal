// Zeichnet die wählbaren App-Symbole „Regal Schwarz“ und „Regal Weiß“ (Einstellungen → Experimentell →
// App-Symbol): zwei Platten im Regal, davor eine Linse aus Glas, die gerade die dritte vergrößert.
//
//   swift Scripts/shelf-icons.swift
//
// Schreibt `AppIcon-Glas-Schwarz.png` und `AppIcon-Glas-Weiss.png` in ihre Bildsätze unter
// `Assets.xcassets/AppIconChoices`, 512 × 512 px auf dem Raster der übrigen Symbole (Körper 824 von 1024).
// Das Skript rechnet die Ebenen samt Lichtbrechung, legt sie als Icon-Composer-Symbol in einen
// temporären Ordner und lässt `ictool` (Teil von Xcode) daraus das Bild mit Glas und Glanz rechnen.
// Mit einem Ordner als Argument legt es dort zusätzlich beide Symbole in voller Größe (1024 px) ab.
import AppKit

let canvas = 1024
let colorSpace = CGColorSpace(name: CGColorSpace.sRGB)!

func outline(_ path: CGPath, width: CGFloat) -> CGPath {
    path.copy(strokingWithWidth: width, lineCap: .round, lineJoin: .round, miterLimit: 10)
}

/// Die Form, ringsum um `distance` vergrößert oder verkleinert.
func grown(_ path: CGPath, by distance: CGFloat) -> CGPath { path.union(outline(path, width: 2 * distance)) }
func shrunk(_ path: CGPath, by distance: CGFloat) -> CGPath { path.subtracting(outline(path, width: 2 * distance)) }

// MARK: - Motiv (Ursprung oben links)

func tile(x: CGFloat, width: CGFloat, height: CGFloat, corner: CGFloat) -> CGPath {
    CGPath(roundedRect: CGRect(x: x - width / 2, y: 512 - height / 2, width: width, height: height),
           cornerWidth: corner, cornerHeight: corner, transform: nil)
}

/// Drei Plattenrücken; der dritte steht hinter dem Glas.
let back = [262, 424, 586].map { tile(x: $0, width: 130, height: 600, corner: 46) }.reduce(CGMutablePath() as CGPath) { $0.union($1) }
/// Die Linse.
let front = tile(x: 664, width: 322, height: 640, corner: 90)
/// Wohin der Rand der Linse schaut: auf den oberen, hellen Teil des dritten Rückens.
let focus = CGPoint(x: 600, y: 420)

// MARK: - Maße und Töne

let contourWidth: CGFloat = 3.6
/// Brechung am Rand des Glases, an der Vorlage gemessen: Tiefe unter dem Rand → Anteil des Wegs zum Brennpunkt.
/// Ganz außen zeigt das Glas den Brennpunkt, gut 60 Punkte weiter innen das, was gerade dahinter liegt.
let bend: [(depth: Double, share: Double)] = [
    (0, 1), (9.5, 0.97), (13.5, 0.48), (17, 0.38), (22, 0.28), (28.5, 0.17), (36, 0.09), (44, 0.04), (62, 0), (2000, 0),
]
/// Verlauf der Form von oben (1) nach unten (0).
let fade: [(position: Double, share: Double)] = [
    (0, 1), (0.0575, 0.968), (0.0969, 0.936), (0.142, 0.908), (0.1983, 0.87), (0.2546, 0.808),
    (0.311, 0.745), (0.3786, 0.653), (0.4406, 0.569), (0.5025, 0.486), (0.5758, 0.388), (0.649, 0.286),
    (0.7223, 0.199), (0.8011, 0.128), (0.8744, 0.071), (0.942, 0.026), (1, 0),
]

/// Eine Farbfassung, alles Grauwerte von 0 bis 255.
struct Look {
    let name: String
    /// Die Form oben und unten.
    let form: (top: Double, bottom: Double)
    /// Der Grund oben und unten.
    let background: (top: Double, bottom: Double)
    /// Die feine Linie um Form und Glas.
    let line: Double
    /// Licht, das sich an der Glaskante fängt.
    let edgeLight: Double
    /// Feiner Rand um das ganze Symbol, damit es sich von einem gleich hellen Grund abhebt.
    var rim: Double? = nil

    var tones: [(position: Double, gray: Double)] {
        fade.map { ($0.position, form.bottom + (form.top - form.bottom) * $0.share) }
    }
}
let looks = [
    Look(name: "Schwarz", form: (192, 38), background: (23.5, 7), line: 0, edgeLight: 45),
    Look(name: "Weiss", form: (70, 0), background: (255, 232), line: 255, edgeLight: 40, rim: 196),
]
var look = looks[0]

// MARK: - Zeichnen

/// Zeichnet mit dem Ursprung oben links.
func image(_ draw: (CGContext) -> Void) -> CGImage {
    let context = CGContext(
        data: nil, width: canvas, height: canvas, bitsPerComponent: 8, bytesPerRow: 0, space: colorSpace,
        bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
    context.translateBy(x: 0, y: CGFloat(canvas))
    context.scaleBy(x: 1, y: -1)
    draw(context)
    return context.makeImage()!
}

/// Deckung von `path` je Bildpunkt, oben links beginnend.
func coverage(_ path: CGPath) -> [UInt8] {
    var pixels = [UInt8](repeating: 0, count: canvas * canvas)
    pixels.withUnsafeMutableBytes { bytes in
        let context = CGContext(
            data: bytes.baseAddress, width: canvas, height: canvas, bitsPerComponent: 8, bytesPerRow: canvas,
            space: CGColorSpaceCreateDeviceGray(), bitmapInfo: 0)!
        context.translateBy(x: 0, y: CGFloat(canvas))
        context.scaleBy(x: 1, y: -1)
        context.setFillColor(gray: 1, alpha: 1)
        context.addPath(path)
        context.fillPath()
    }
    return pixels
}

/// Abstand jedes Bildpunkts in `path` zu dessen Rand (Abstandstransformation nach Felzenszwalb
/// und Huttenlocher: erst je Spalte, dann je Zeile).
func depths(_ path: CGPath) -> [Float] {
    let far: Float = 1e9
    var squares = coverage(path).map { $0 > 127 ? far : 0 }
    func pass(_ index: (Int) -> Int) {
        let line = (0..<canvas).map { squares[index($0)] }
        var parabolas = [0], limits: [Float] = [-far]
        for q in 1..<canvas {
            var crossing: Float
            while true {
                let r = parabolas.last!
                crossing = ((line[q] + Float(q * q)) - (line[r] + Float(r * r))) / Float(2 * (q - r))
                guard crossing <= limits.last!, parabolas.count > 1 else { break }
                parabolas.removeLast()
                limits.removeLast()
            }
            parabolas.append(q)
            limits.append(crossing)
        }
        var k = 0
        for q in 0..<canvas {
            while k + 1 < limits.count, limits[k + 1] < Float(q) { k += 1 }
            let r = parabolas[k]
            squares[index(q)] = Float((q - r) * (q - r)) + line[r]
        }
    }
    for x in 0..<canvas { pass { $0 * canvas + x } }
    for y in 0..<canvas { pass { y * canvas + $0 } }
    return squares.map { $0.squareRoot() }
}

func share(_ depth: Double) -> Double {
    let next = max(1, bend.firstIndex { $0.depth >= depth } ?? bend.count - 1)
    let (from, to) = (bend[next - 1], bend[next])
    return from.share + (to.share - from.share) * (max(0, depth) - from.depth) / (to.depth - from.depth)
}

/// Die hintere Form mit Verlauf, heller Kante und feiner Kontur, so wie sie hinter dem Glas liegt.
func backImage(contour hasContour: Bool, rim: CGFloat, scale: Int = 1) -> CGImage {
    let size = canvas * scale
    let context = CGContext(
        data: nil, width: size, height: size, bitsPerComponent: 8, bytesPerRow: size * 4, space: colorSpace,
        bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
    context.translateBy(x: 0, y: CGFloat(size))
    context.scaleBy(x: CGFloat(scale), y: -CGFloat(scale))
    if hasContour {
        context.setFillColor(gray: look.line / 255, alpha: 1)
        context.addPath(grown(back, by: contourWidth))
        context.fillPath()
    }
    func fill(_ shape: CGPath, _ gain: Double) {
        let box = back.boundingBox
        context.saveGState()
        context.addPath(shape)
        context.clip()
        let colors = look.tones.map { CGColor(colorSpace: colorSpace, components: Array(repeating: CGFloat(min(255, $0.gray * gain) / 255), count: 3) + [1])! }
        let gradient = CGGradient(colorsSpace: colorSpace, colors: colors as CFArray, locations: look.tones.map { CGFloat($0.position) })!
        context.drawLinearGradient(gradient, start: CGPoint(x: 0, y: box.minY), end: CGPoint(x: 0, y: box.maxY), options: [])
        context.restoreGState()
    }
    fill(back, 1.1)
    fill(rim > 0 ? shrunk(back, by: rim) : back, 1)
    return context.makeImage()!
}

/// Was man durch das Glas sieht: jeder Punkt am Rand holt sein Bild von weiter innen.
func lensImage() -> CGImage {
    let scale = 2, size = canvas * scale, samples = 4
    let scene = backImage(contour: true, rim: 5, scale: scale)
    let data = scene.dataProvider!.data! as Data
    let source = [UInt8](data)
    let depth = depths(front)
    func depthAt(_ x: Double, _ y: Double) -> Double {
        let fx = min(max(x - 0.5, 0), 1022.99), fy = min(max(y - 0.5, 0), 1022.99)
        let ix = Int(fx), iy = Int(fy), u = fx - Double(ix), v = fy - Double(iy), i = iy * canvas + ix
        let top = Double(depth[i]) * (1 - u) + Double(depth[i + 1]) * u
        let low = Double(depth[i + canvas]) * (1 - u) + Double(depth[i + canvas + 1]) * u
        return max(0, top * (1 - v) + low * v - 0.5)
    }
    var pixels = [UInt8](repeating: 0, count: canvas * canvas * 4)
    let box = front.boundingBox.insetBy(dx: -3, dy: -3)
    for y in Int(box.minY)..<Int(box.maxY) {
        for x in Int(box.minX)..<Int(box.maxX) {
            var sum = (gray: 0.0, alpha: 0.0)
            for sy in 0..<samples { for sx in 0..<samples {
                let px = Double(x) + (Double(sx) + 0.5) / Double(samples), py = Double(y) + (Double(sy) + 0.5) / Double(samples)
                let inside = depthAt(px, py), amount = share(inside)
                let qx = px + (Double(focus.x) - px) * amount, qy = py + (Double(focus.y) - py) * amount
                let ix = min(max(Int(qx * Double(scale)), 0), size - 1), iy = min(max(Int(qy * Double(scale)), 0), size - 1)
                let i = iy * scene.bytesPerRow + ix * 4
                sum.gray += min(Double(source[i + 3]), Double(source[i]) + look.edgeLight * exp(-inside / 9) * Double(source[i + 3]) / 255); sum.alpha += Double(source[i + 3])
            } }
            let i = (y * canvas + x) * 4, count = Double(samples * samples)
            for c in 0..<3 { pixels[i + c] = UInt8(sum.gray / count + 0.5) }
            pixels[i + 3] = UInt8(sum.alpha / count + 0.5)
        }
    }
    let refracted = CGImage(
        width: canvas, height: canvas, bitsPerComponent: 8, bitsPerPixel: 32, bytesPerRow: canvas * 4, space: colorSpace,
        bitmapInfo: CGBitmapInfo(rawValue: CGImageAlphaInfo.premultipliedLast.rawValue),
        provider: CGDataProvider(data: Data(pixels) as CFData)!, decode: nil, shouldInterpolate: false, intent: .defaultIntent)!
    return image { context in
        context.addPath(front)
        context.clip()
        context.translateBy(x: 0, y: CGFloat(canvas))
        context.scaleBy(x: 1, y: -1)
        context.draw(refracted, in: CGRect(x: 0, y: 0, width: canvas, height: canvas))
    }
}

/// Die hintere Form, soweit sie neben dem Glas liegt.
func visibleBack() -> CGImage {
    let whole = backImage(contour: false, rim: 0)
    return image { context in
        // Reicht ein Stück unter das Glas, sonst glänzt dort eine Kante.
        context.addPath(back.subtracting(shrunk(front, by: 3)))
        context.clip()
        context.translateBy(x: 0, y: CGFloat(canvas))
        context.scaleBy(x: 1, y: -1)
        context.draw(whole, in: CGRect(x: 0, y: 0, width: canvas, height: canvas))
    }
}

/// Eine feine Linie außen um das Glas.
func glassContour() -> CGImage {
    image { context in
        context.setFillColor(gray: look.line / 255, alpha: 1)
        context.addPath(grown(front, by: contourWidth).subtracting(front))
        context.fillPath()
    }
}

/// Ringsum etwas größer als `shape`; liegt darunter und schaut als feine Linie hervor.
func contour(_ shape: CGPath, without hidden: CGPath? = nil) -> CGImage {
    image { context in
        context.setFillColor(gray: look.line / 255, alpha: 1)
        context.addPath(grown(shape, by: contourWidth))
        context.fillPath()
        guard let hidden else { return }
        context.setBlendMode(.clear)
        context.addPath(hidden)
        context.fillPath()
    }
}

// MARK: - Ausgabe

func color(_ gray: Double) -> String {
    let value = String(format: "%.5f", gray / 255)
    return "\"extended-srgb:\(value),\(value),\(value),1.00000\""
}

func write(_ image: CGImage, to url: URL) throws {
    try NSBitmapImageRep(cgImage: image).representation(using: .png, properties: [:])!.write(to: url)
}

/// Legt die Fassung `look` als Icon-Composer-Symbol ab.
func writeBundle(to bundle: URL) throws {
    // Die vorderste Ebene zuerst.
    let layers: [(name: String, image: CGImage, glass: Bool, specular: Bool)] = [
        ("Linse", lensImage(), true, false),
        ("KanteVorn", glassContour(), false, false),
        ("Form", visibleBack(), true, true),
        ("KanteHinten", contour(back, without: front), false, false),
    ]
    let groups = layers.map { layer in """
        {
          "layers" : [ { "glass" : \(layer.glass), "image-name" : "\(layer.name).png", "name" : "\(layer.name)" } ],
          "shadow" : { "kind" : "\(layer.glass ? "neutral" : "none")", "opacity" : \(layer.glass ? 0.5 : 0) },
          "specular" : \(layer.specular),
          "translucency" : { "enabled" : false, "value" : 0.3 }
        }
    """ }.joined(separator: ",\n")
    let assets = bundle.appendingPathComponent("Assets")
    try FileManager.default.createDirectory(at: assets, withIntermediateDirectories: true)
    for layer in layers { try write(layer.image, to: assets.appendingPathComponent("\(layer.name).png")) }
    try """
    {
      "fill" : {
        "linear-gradient" : [ \(color(look.background.top)), \(color(look.background.bottom)) ],
        "orientation" : { "start" : { "x" : 0.5, "y" : 0.15 }, "stop" : { "x" : 0.5, "y" : 1 } }
      },
      "groups" : [
    \(groups)
      ],
      "supported-platforms" : { "squares" : [ "macOS" ] }
    }
    """.write(to: bundle.appendingPathComponent("icon.json"), atomically: true, encoding: .utf8)
}

/// Führt ein Programm aus und gibt seine Ausgabe zurück; ein Fehler bricht das Skript ab.
@discardableResult func run(_ tool: String, _ arguments: String...) throws -> String {
    let process = Process(), pipe = Pipe()
    process.executableURL = URL(fileURLWithPath: tool)
    process.arguments = arguments
    process.standardOutput = pipe
    try process.run()
    let output = pipe.fileHandleForReading.readDataToEndOfFile()
    process.waitUntilExit()
    guard process.terminationStatus == 0 else {
        FileHandle.standardError.write(Data("\(tool) fehlgeschlagen\n".utf8))
        exit(1)
    }
    return String(decoding: output, as: UTF8.self).trimmingCharacters(in: .whitespacesAndNewlines)
}

/// Das gerechnete Symbol auf dem Raster für Mac-Symbole: der Körper füllt 824 von 1024.
func onGrid(_ icon: CGImage, side: Int) -> CGImage {
    let context = CGContext(
        data: nil, width: side, height: side, bitsPerComponent: 8, bytesPerRow: 0, space: colorSpace,
        bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
    context.interpolationQuality = .high
    let body = CGFloat(side) * 824 / 1024, margin = (CGFloat(side) - body) / 2
    let frame = CGRect(x: margin, y: margin, width: body, height: body)
    context.draw(icon, in: frame)
    if let rim = look.rim {
        context.setBlendMode(.sourceAtop)
        context.setFillColor(gray: rim / 255, alpha: 1)
        context.fill(frame)
        context.setBlendMode(.normal)
        let width = CGFloat(side) / 256
        context.draw(icon, in: frame.insetBy(dx: width, dy: width))
    }
    return context.makeImage()!
}

let project = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent()
let choices = project.appendingPathComponent("Plattenregal/Assets.xcassets/AppIconChoices")
let masters = CommandLine.arguments.dropFirst().first.map { URL(fileURLWithPath: $0) }
let ictool = try run("/usr/bin/xcode-select", "-p") + "/../Applications/Icon Composer.app/Contents/Executables/ictool"
let work = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
defer { try? FileManager.default.removeItem(at: work) }

for version in looks {
    look = version
    let name = "AppIcon-Glas-\(look.name)"
    let bundle = work.appendingPathComponent("\(name).icon"), rendered = work.appendingPathComponent("\(name).png")
    try writeBundle(to: bundle)
    try run(ictool, bundle.path, "--export-image", "--output-file", rendered.path, "--platform", "macOS",
            "--rendition", "Default", "--width", "1024", "--height", "1024", "--scale", "1", "--design-generation", "27")
    let icon = NSBitmapImageRep(data: try Data(contentsOf: rendered))!.cgImage!
    let set = choices.appendingPathComponent("\(name).imageset")
    try FileManager.default.createDirectory(at: set, withIntermediateDirectories: true)
    try write(onGrid(icon, side: 512), to: set.appendingPathComponent("\(name).png"))
    try """
    {
      "images" : [
        {
          "filename" : "\(name).png",
          "idiom" : "universal",
          "scale" : "2x"
        }
      ],
      "info" : {
        "author" : "xcode",
        "version" : 1
      }
    }

    """.write(to: set.appendingPathComponent("Contents.json"), atomically: true, encoding: .utf8)
    if let masters {
        try FileManager.default.createDirectory(at: masters, withIntermediateDirectories: true)
        try write(onGrid(icon, side: 1024), to: masters.appendingPathComponent("\(name).png"))
    }
    print(name)
}
