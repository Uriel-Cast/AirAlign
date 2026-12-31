// Convierte textos en trazos SVG con CoreText, para que se vean igual en cualquier equipo.
// Entrada (stdin): {"fonts": {clave: ruta}, "items": [{"k", "f", "s", "t", "ls"}]}
// Salida (stdout): {"textos": {k: {"d": trazo completo, "w": ancho, "g": [[letra, x]]}}, "letras": {letra: trazo a tamaño 100}}
// Con «g» y «letras» cada letra se guarda una sola vez por imagen.
import AppKit
import CoreText
import Foundation

struct Pedido: Decodable { let k: String; let f: String; let s: Double; let t: String; let ls: Double }
struct Entrada: Decodable { let fonts: [String: String]; let items: [Pedido] }

let entrada = try JSONDecoder().decode(Entrada.self, from: FileHandle.standardInput.readDataToEndOfFile())
var descriptores: [String: CTFontDescriptor] = [:]
for (clave, ruta) in entrada.fonts {
    let lista = CTFontManagerCreateFontDescriptorsFromURL(URL(fileURLWithPath: ruta) as CFURL) as! [CTFontDescriptor]
    descriptores[clave] = lista[0]
}

// CoreText dibuja hacia arriba y SVG hacia abajo: se invierte la y.
func dibujar(_ trazo: CGPath, _ dx: CGFloat, _ n: (CGFloat) -> String) -> String {
    var d = ""
    trazo.applyWithBlock { e in
        let q = e.pointee.points
        func punto(_ j: Int) -> String { "\(n(q[j].x + dx)) \(n(-q[j].y))" }
        switch e.pointee.type {
        case .moveToPoint: d += "M\(punto(0))"
        case .addLineToPoint: d += "L\(punto(0))"
        case .addQuadCurveToPoint: d += "Q\(punto(0)) \(punto(1))"
        case .addCurveToPoint: d += "C\(punto(0)) \(punto(1)) \(punto(2))"
        case .closeSubpath: d += "Z"
        @unknown default: break
        }
    }
    return d
}

var salida: [String: [String: Any]] = [:]
var letras: [String: String] = [:]
for p in entrada.items {
    let fuente = CTFontCreateWithFontDescriptor(descriptores[p.f]!, CGFloat(p.s), nil)
    let texto = NSAttributedString(string: p.t, attributes: [.font: fuente as NSFont, .kern: p.ls])
    let linea = CTLineCreateWithAttributedString(texto)
    var d = ""
    var usos: [[Any]] = []
    let n = { (v: CGFloat) -> String in
        let r = (Double(v) * 10).rounded() / 10
        return r == r.rounded() ? String(Int(r)) : String(r)
    }
    for run in CTLineGetGlyphRuns(linea) as! [CTRun] {
        let total = CTRunGetGlyphCount(run)
        var glifos = [CGGlyph](repeating: 0, count: total)
        var posiciones = [CGPoint](repeating: .zero, count: total)
        CTRunGetGlyphs(run, CFRange(), &glifos)
        CTRunGetPositions(run, CFRange(), &posiciones)
        let usada = (CTRunGetAttributes(run) as NSDictionary)[kCTFontAttributeName as String] as! CTFont
        let patron = CTFontCreateCopyWithAttributes(usada, 100, nil, nil)
        for i in 0..<total {
            guard let trazo = CTFontCreatePathForGlyph(usada, glifos[i], nil) else { continue }
            let dx = posiciones[i].x
            d += dibujar(trazo, dx, n)
            let letra = "\(CTFontCopyPostScriptName(usada)):\(glifos[i])"
            if letras[letra] == nil, let grande = CTFontCreatePathForGlyph(patron, glifos[i], nil) {
                letras[letra] = dibujar(grande, 0) { v in String(Int(Double(v).rounded())) }
            }
            usos.append([letra, (Double(dx) * 100 / p.s).rounded()])
        }
    }
    salida[p.k] = ["d": d, "g": usos, "w": CTLineGetTypographicBounds(linea, nil, nil, nil)]
}
FileHandle.standardOutput.write(try JSONSerialization.data(withJSONObject: ["textos": salida, "letras": letras]))
