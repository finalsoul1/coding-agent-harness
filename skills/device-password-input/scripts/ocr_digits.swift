// usage: ocr_digits <png>
// 키패드 숫자를 "<digit> <x> <y>" 로 출력한다. 좌표는 왼쪽 위 기준 0~1 비율이다.
// Vision 은 키패드의 숫자 한 글자, 특히 「0」을 자주 놓친다. 그래서 인식한 숫자로 3열 격자를 만들고
// 글자가 없는데 그려진 것이 있는 칸은 잘라서 다시 인식한다. 그래도 못 읽은 칸 중
// 세로로 긴 모양(숫자)만 "? <x> <y>" 로 출력한다. 가로로 긴 ← 버튼은 제외한다.
import AppKit
import Vision

func recognize(_ cg: CGImage) throws -> [VNRecognizedTextObservation] {
    let request = VNRecognizeTextRequest()
    request.recognitionLevel = .accurate
    request.usesLanguageCorrection = false
    try VNImageRequestHandler(cgImage: cg).perform([request])
    return request.results ?? []
}

func singleChar(_ obs: VNRecognizedTextObservation) -> String? {
    guard var text = obs.topCandidates(1).first?.string.trimmingCharacters(in: .whitespaces),
          text.count == 1 else { return nil }
    if text == "O" || text == "o" { text = "0" }
    return text
}

func isDigit(_ s: String) -> Bool { s.first!.isASCII && s.first!.isNumber }

let url = URL(fileURLWithPath: CommandLine.arguments[1])
guard let image = NSImage(contentsOf: url),
      let cg = image.cgImage(forProposedRect: nil, context: nil, hints: nil) else {
    FileHandle.standardError.write("cannot read image\n".data(using: .utf8)!)
    exit(1)
}
let w = Double(cg.width), h = Double(cg.height)

var labels: [(String, Double, Double)] = []
for obs in try recognize(cg) {
    guard let text = singleChar(obs) else { continue }
    labels.append((text, Double(obs.boundingBox.midX), Double(1 - obs.boundingBox.midY)))
}
// 키패드는 화면 아래쪽에 있으므로 위쪽의 안내 문구 숫자(「6자리」 등)는 제외한다.
var digits = labels.filter { isDigit($0.0) && $0.2 >= 0.4 }

func clusters(_ values: [Double], _ tol: Double) -> [Double] {
    var out: [Double] = []
    for v in values.sorted() where out.last.map({ v - $0 > tol }) ?? true { out.append(v) }
    return out
}
let cols = clusters(digits.map { $0.1 }, 0.05)
var rows = clusters(digits.map { $0.2 }, 0.03)
if cols.count != 3 || rows.count < 2 {
    for d in digits { print(d.0, d.1, d.2) }
    exit(0)
}
let dx = (cols[2] - cols[0]) / 2
let dy = zip(rows.dropFirst(), rows).map { $0 - $1 }.min()!
// 숫자 키패드는 4행이다. 인식한 숫자가 없는 행이 있으면 간격을 기준으로 위아래에 채운다.
while rows.count < 4 && rows.last! + dy < 0.98 { rows.append(rows.last! + dy) }
if rows.count >= 2 && rows.count < 4 {
    let filled = Set(rows.map { Int(($0 - rows[0]) / dy + 0.5) })
    for i in 0..<4 where !filled.contains(i) { rows.append(rows[0] + Double(i) * dy) }
}

let rep = NSBitmapImageRep(cgImage: cg)
func lum(_ x: Double, _ y: Double) -> Double? {
    guard let c = rep.colorAt(x: Int(x * w), y: Int(y * h))?.usingColorSpace(.deviceRGB) else { return nil }
    return 0.299 * c.redComponent + 0.587 * c.greenComponent + 0.114 * c.blueComponent
}

// 칸 안에서 배경과 밝기가 다른 픽셀의 경계 상자. 없으면 nil.
func inkBox(_ cx: Double, _ cy: Double) -> (Double, Double)? {
    let hx = dx * 0.4, hy = dy * 0.4
    guard let bg = lum(cx - hx, cy - hy) else { return nil }
    var minX = 1.0, maxX = 0.0, minY = 1.0, maxY = 0.0
    var y = cy - hy
    while y < cy + hy {
        var x = cx - hx
        while x < cx + hx {
            if let l = lum(x, y), abs(l - bg) > 0.3 {
                minX = min(minX, x); maxX = max(maxX, x); minY = min(minY, y); maxY = max(maxY, y)
            }
            x += 1.5 / w
        }
        y += 1.5 / h
    }
    return maxX > minX ? ((maxX - minX) * w, (maxY - minY) * h) : nil
}

for cy in rows {
    for cx in cols where !labels.contains(where: { abs($0.1 - cx) < dx / 2 && abs($0.2 - cy) < dy / 2 }) {
        guard let (bw, bh) = inkBox(cx, cy) else { continue }
        // 잘라낸 크기에 따라 인식 여부가 달라져서 여러 크기로 시도한다.
        var found: String?
        for scale in [0.5, 0.6, 0.7, 0.8, 0.9] where found == nil {
            let side = min(dx * w, dy * h) * scale
            let rect = CGRect(x: cx * w - side / 2, y: cy * h - side / 2, width: side, height: side)
            if let crop = cg.cropping(to: rect) {
                found = try recognize(crop).compactMap(singleChar).first(where: isDigit)
            }
        }
        if let d = found, !digits.contains(where: { $0.0 == d }) {
            digits.append((d, cx, cy))
        } else if bh > bw * 1.1 {
            print("?", cx, cy)
        }
    }
}
for d in digits { print(d.0, d.1, d.2) }
