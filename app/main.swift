import AppKit

/// Qwen4Status (Splash-only, panel edition): a minimal dark floating panel
/// anchored under the menu-bar icon — artistic header with the running model
/// in big type, live performance figures, and everything else behind a
/// "Models & Options" disclosure. Polls Splash for live activity.

private func run(_ path: String, _ arguments: [String]) throws -> String {
    let process = Process()
    let output = Pipe()
    process.executableURL = URL(fileURLWithPath: path)
    process.arguments = arguments
    process.standardOutput = output
    process.standardError = output
    try process.run()
    let data = output.fileHandleForReading.readDataToEndOfFile()
    process.waitUntilExit()
    let message = String(decoding: data, as: UTF8.self)
    guard process.terminationStatus == 0 else {
        throw NSError(domain: "Local Model", code: Int(process.terminationStatus),
                      userInfo: [NSLocalizedDescriptionKey: message.trimmingCharacters(in: .whitespacesAndNewlines)])
    }
    return message
}

// MARK: - Metrics snapshot

private struct Perf {
    var decodeTPS: Double?
    var prefillTPS: Double?
    var ttftP50: Double?
    var itlP50: Double?
    var draftRatio: Double?
    var draftAccepted: Double?
    var draftDrafted: Double?
    var cacheHitRatio: Double?
    var cacheReused: Double?
    var cachePrompt: Double?
    var decoding: Double?
    var prefilling: Double?
    var active: Double?
    var generating: Bool {
        (decoding ?? 0) > 0 || (prefilling ?? 0) > 0 || (active ?? 0) > 0
    }
    var waiting: Double?
    var queued: Double?
    var requestsDone: Double?
    var requestsFailed: Double?
    var outputTokens: Double?
    var memoryPressure: String?
    var thermalState: String?
    var fixedCurrent: Double?
    var fixedCap: Double?
    var kvCurrent: Double?
    var diskUsed: Double?
    var diskLimit: Double?
}

private func metricValue(_ name: String, in text: String) -> Double? {
    for line in text.split(separator: "\n") {
        let s = String(line)
        if s.hasPrefix(name + " ") {
            let parts = s.split(separator: " ")
            if parts.count >= 2, let v = Double(parts[1]) { return v }
        }
    }
    return nil
}

private func labeledValue(contains fragments: [String], in text: String) -> Double? {
    for line in text.split(separator: "\n") {
        let s = String(line)
        if fragments.allSatisfy({ s.contains($0) }) {
            let parts = s.split(separator: " ")
            if let last = parts.last, let v = Double(last) { return v }
        }
    }
    return nil
}

private func activeState(_ name: String, in text: String) -> String? {
    for line in text.split(separator: "\n") {
        let s = String(line)
        guard s.hasPrefix(name + "{state=\""), s.hasSuffix(" 1") else { continue }
        if let open = s.firstIndex(of: "\""),
           let close = s[open...].range(of: "\"", options: [], range: s.index(after: open)..<s.endIndex) {
            return String(s[s.index(after: open)..<close.lowerBound]).capitalized
        }
    }
    return nil
}

private func parsePerf(_ text: String, full: Bool = true) -> Perf {
    var p = Perf()
    // The frontend can release a request while the scheduler is still decoding.
    for line in text.split(separator: "\n") where line.first != "#" {
        let fields = line.split(separator: " ", maxSplits: 1)
        guard fields.count == 2 else { continue }
        switch fields[0] {
        case "splash_scheduler_decoding": p.decoding = Double(fields[1])
        case "splash_scheduler_prefilling": p.prefilling = Double(fields[1])
        case "splash_frontend_active": p.active = Double(fields[1])
        case "splash_requests_failed_total": p.requestsFailed = Double(fields[1])
        case "splash_decode_tokens_per_second": p.decodeTPS = Double(fields[1])
        default: break
        }
    }
    guard full else { return p }
    p.prefillTPS = metricValue("splash_prefill_tokens_per_second", in: text)
    p.ttftP50 = metricValue("splash_ttft_p50_milliseconds", in: text)
    p.itlP50 = metricValue("splash_itl_p50_milliseconds", in: text)
    p.draftRatio = metricValue("splash_draft_acceptance_ratio", in: text)
    p.draftAccepted = metricValue("splash_accepted_draft_tokens_total", in: text)
    p.draftDrafted = metricValue("splash_drafted_tokens_total", in: text)
    p.cacheHitRatio = metricValue("splash_cache_token_hit_ratio", in: text)
    p.cacheReused = metricValue("splash_cache_reused_tokens_total", in: text)
    p.cachePrompt = metricValue("splash_cache_prompt_tokens_total", in: text)
    p.waiting = metricValue("splash_frontend_waiting", in: text)
    p.queued = metricValue("splash_scheduler_queued", in: text)
    p.requestsDone = metricValue("splash_requests_completed_total", in: text)
    p.outputTokens = metricValue("splash_decode_output_tokens_total", in: text)
    p.memoryPressure = activeState("splash_memory_pressure", in: text)
    p.thermalState = activeState("splash_thermal_state", in: text)
    p.fixedCurrent = labeledValue(contains: ["account=\"fixed\"", "measure=\"current\""], in: text)
    p.fixedCap = labeledValue(contains: ["account=\"fixed\"", "measure=\"cap\""], in: text)
    p.kvCurrent = labeledValue(contains: ["account=\"kv\"", "measure=\"current\""], in: text)
    p.diskUsed = metricValue("splash_disk_used_bytes", in: text)
    p.diskLimit = metricValue("splash_disk_limit_bytes", in: text)
    return p
}

// MARK: - Formatting

private func fmtRate(_ v: Double?) -> String {
    guard let v else { return "—" }
    return v.formatted(.number.precision(.fractionLength(0...1)))
}

private func fmtPct(_ v: Double?) -> String {
    guard let v else { return "—" }
    return (v * 100).formatted(.number.precision(.fractionLength(0...1))) + "%"
}

private func fmtMs(_ v: Double?) -> String {
    guard let v else { return "—" }
    return v.formatted(.number.precision(.fractionLength(0...1))) + " ms"
}

private func fmtTokens(_ v: Double?) -> String {
    guard let v else { return "—" }
    if v >= 1_000_000 { return (v / 1_000_000).formatted(.number.precision(.fractionLength(0...2))) + "M" }
    if v >= 1_000 { return (v / 1_000).formatted(.number.precision(.fractionLength(0...1))) + "K" }
    return Int(v).formatted(.number)
}

private func fmtCount(_ v: Double?) -> String {
    guard let v else { return "—" }
    return Int(v).formatted(.number)
}

private func fmtGB(_ bytes: Double?) -> String {
    guard let bytes else { return "—" }
    return (bytes / 1_000_000_000).formatted(.number.precision(.fractionLength(0...1))) + " GB"
}

// MARK: - Views

private final class FlipView: NSView {
    override var isFlipped: Bool { true }
}

private final class RowView: NSView {
    var onClick: (() -> Void)?

    override init(frame frameRect: NSRect) {
        super.init(frame: frameRect)
        wantsLayer = true
        layer?.cornerRadius = 8
        layer?.backgroundColor = NSColor.clear.cgColor
        addTrackingArea(NSTrackingArea(rect: bounds, options: [.mouseEnteredAndExited, .activeInActiveApp], owner: self, userInfo: nil))
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }

    override func mouseEntered(with event: NSEvent) {
        layer?.backgroundColor = NSColor.white.withAlphaComponent(0.06).cgColor
    }

    override func mouseExited(with event: NSEvent) {
        layer?.backgroundColor = NSColor.clear.cgColor
    }

    override func mouseDown(with event: NSEvent) {
        super.mouseDown(with: event)
        onClick?()
    }
}

/// Keep the print anchored when the options list expands.
private final class ArtView: NSView {
    private static let printImage = Bundle.main.url(forResource: "Kagerou", withExtension: "png")
        .flatMap { NSImage(contentsOf: $0) }
    override var isFlipped: Bool { true }
    override func hitTest(_ point: NSPoint) -> NSView? { nil }

    override func draw(_ dirtyRect: NSRect) {
        let ink = NSColor(srgbRed: 0.035, green: 0.041, blue: 0.063, alpha: 1)
        ink.setFill()
        bounds.fill()
        guard let image = Self.printImage, let ctx = NSGraphicsContext.current?.cgContext else { return }
        let w = bounds.width
        let h = w * image.size.height / image.size.width
        ctx.interpolationQuality = .high
        image.draw(in: NSRect(x: 0, y: 0, width: w, height: h), from: .zero,
                   operation: .sourceOver, fraction: 1, respectFlipped: true, hints: nil)

        func shade(_ opacity: [CGFloat], _ stops: [CGFloat], to end: CGPoint) {
            let colors = opacity.map { ink.withAlphaComponent($0).cgColor }
            if let gradient = CGGradient(colorsSpace: CGColorSpace(name: CGColorSpace.sRGB),
                                         colors: colors as CFArray, locations: stops) {
                ctx.drawLinearGradient(gradient, start: .zero, end: end, options: .drawsAfterEndLocation)
            }
        }
        // Preserve the moon and eyes, then fade to ink beneath the controls.
        shade([0.04, 0.08, 0.70, 0.74, 1], [0, 0.29, 0.37, 0.82, 1],
              to: CGPoint(x: 0, y: h))
        let center = CGPoint(x: w * 0.60, y: h * 0.29)
        if let shadow = CGGradient(colorsSpace: CGColorSpace(name: CGColorSpace.sRGB),
                                   colors: [ink.withAlphaComponent(0.68).cgColor,
                                            ink.withAlphaComponent(0).cgColor] as CFArray,
                                   locations: [0, 1]) {
            ctx.drawRadialGradient(shadow, startCenter: center, startRadius: w * 0.14,
                                   endCenter: center, endRadius: w * 0.39,
                                   options: .drawsBeforeStartLocation)
        }
    }
}

// MARK: - Controller

private enum MenpoArtwork {
    static func icon(size: CGFloat = 20, eyes: NSColor = .systemGreen, openness: CGFloat = 1) -> NSImage {
        NSImage(size: .init(width:size,height:size), flipped:true) { _ in
            guard let ctx = NSGraphicsContext.current?.cgContext else { return false }
            ctx.scaleBy(x:size/100,y:size/100)
            let small = size < 40
            func rgb(_ h:Int)->NSColor { NSColor(srgbRed:CGFloat(h>>16)/255,green:CGFloat(h>>8 & 255)/255,blue:CGFloat(h & 255)/255,alpha:1) }
            let ink=rgb(0x100f17), bone=rgb(0xfff1d6), gold=rgb(0xf5be5d), red=rgb(0xe44a36), wine=rgb(0x831f2a), steel=rgb(0x627993), pale=rgb(0xbdd2dc)
            func path(_ str:String,_ color:NSColor,_ bottom:NSColor? = nil){
                var tokens=str.split(separator:" ")[...]
                func n()->CGFloat {CGFloat(Double(tokens.removeFirst())!)}
                func p()->CGPoint {CGPoint(x:n(),y:n())}
                ctx.beginPath()
                while !tokens.isEmpty {
                    switch tokens.removeFirst() {
                    case "M":ctx.move(to:p())
                    case "L":ctx.addLine(to:p())
                    case "C":let a=p(),b=p();ctx.addCurve(to:p(),control1:a,control2:b)
                    case "Z":ctx.closePath()
                    default:preconditionFailure()
                    }
                }
                if let bottom {
                    let rect=ctx.boundingBoxOfPath
                    ctx.saveGState()
                    ctx.clip(using:.evenOdd)
                    let gradient=CGGradient(colorsSpace:CGColorSpace(name:CGColorSpace.sRGB),colors:[color.cgColor,bottom.cgColor] as CFArray,locations:nil)!
                    ctx.drawLinearGradient(gradient,start:CGPoint(x:0,y:rect.minY),end:CGPoint(x:0,y:rect.maxY),options:[])
                    ctx.restoreGState()
                } else {ctx.setFillColor(color.cgColor);ctx.drawPath(using:.eoFill)}
            }
            func oval(_ x:CGFloat,_ y:CGFloat,_ w:CGFloat,_ h:CGFloat,_ color:NSColor){
                ctx.setFillColor(color.cgColor);ctx.fillEllipse(in:CGRect(x:x-w/2,y:y-h/2,width:w,height:h))
            }
            func pair(_ draw:()->Void){
                draw();ctx.saveGState();ctx.translateBy(x:100,y:0);ctx.scaleBy(x:-1,y:1);draw();ctx.restoreGState()
            }
            let brass=rgb(0xb26a27), sun=rgb(0xffdf8d), black=rgb(0x080a11)
            let iron=rgb(0x273549), rim=rgb(0x8298ad), lacquer=rgb(0xc32820)
            func stud(_ x:CGFloat,_ y:CGFloat,_ r:CGFloat) {
                oval(x,y+0.3,r*2.5,r*2.5,black)
                oval(x,y,r*2,r*2,brass)
                oval(x,y-0.2*r,r*1.78,r*1.45,sun)
                oval(x-0.28*r,y-0.5*r,r*0.7,r*0.54,bone)
            }
            // Kabuto bowl and overlapping neck plates.
            path("M 7 45 C 8 -5 92 -5 93 45 L 99 77 L 73 86 L 50 98 L 27 86 L 1 77 Z",iron,black)
            path("M 10 40 C 13 -3 87 -3 90 40 Z",rim,iron)
            pair {
                path("M 49 8 C 32 9 18 19 15 37 L 34 34 C 34 18 42 11 49 8 Z",steel,ink)
                path("M 48 8 C 39 11 33 19 32 33 L 29 35 C 30 20 38 11 48 8 Z",pale,steel)
                path("M 48 8 L 50 8 L 50 31 L 46 32 Z",pale,iron)
                for i in 0..<3 {
                    ctx.saveGState()
                    ctx.translateBy(x:CGFloat(-2*i),y:CGFloat(i*10))
                    path("M 10 42 L 25 46 L 32 65 L 5 55 Z",black)
                    path("M 11 44 L 24 47 L 30 62 L 6 54 Z",steel,iron)
                    path("M 6 53 L 29 60 L 30 63 L 6 55 Z",sun,brass)
                    if !small {
                        path("M 10 48 L 23 52 L 24 54 L 9 50 Z",black)
                        for j in 0..<3 {
                            ctx.saveGState()
                            ctx.translateBy(x:CGFloat(j)*4.4,y:CGFloat(j)*1.45)
                            path("M 12 46 L 14 47 L 12 52 L 10 51 Z",red,wine)
                            ctx.restoreGState()
                        }
                    }
                    ctx.restoreGState()
                }
            }
            path("M 14 39 L 86 39 L 79 69 L 70 88 L 50 99 L 30 88 L 21 69 Z",black)
            // A folded crescent with a burnished edge.
            pair {
                path("M 51 27 C 32 25 15 12 6 1 C 10 21 25 35 46 38 L 51 36 Z",bone,brass)
                path("M 6 1 C 19 20 35 27 47 31 L 51 27 C 32 25 15 12 6 1 Z",bone,sun)
                path("M 6 1 C 17 26 35 33 47 36 L 46 38 C 25 35 10 21 6 1 Z",brass,sun)
                if !small {
                    path("M 12 9 C 23 21 37 28 47 31 L 46 32 C 33 28 22 22 12 9 Z",bone)
                }
            }
            path("M 3 36 C 27 36 38 32 50 30 C 62 32 73 36 97 36 L 93 47 L 72 43 L 50 49 L 28 43 L 7 47 Z",black)
            pair {
                path("M 3 35 C 23 35 36 32 50 29 L 50 46 C 35 40 21 41 6 44 Z",red,wine)
                path("M 3 35 C 23 35 36 32 50 29 L 50 31 C 35 34 19 37 4 36 Z",sun,brass)
                path("M 6 44 C 23 38 37 39 50 43 L 50 46 C 35 40 21 41 6 44 Z",lacquer,ink)
                if small { stud(12,39,1.85) } else { stud(12,39,1.2); stud(19,38.2,1.1) }
            }
            path("M 50 15 L 61 29 L 50 44 L 39 29 Z",black)
            path("M 50 17 L 59 29 L 50 42 L 41 29 Z",sun,brass)
            path("M 50 17 L 50 29 L 41 29 Z M 50 29 L 59 29 L 50 42 Z",bone,gold)
            path("M 50 22 L 55 29 L 50 36 L 45 29 Z",wine,red)
            path("M 50 22 L 50 30 L 45 29 Z",rgb(0xff9062))
            // Inset, animated eye slits.
            pair {
                path("M 18 44 C 28 41 39 44 47 50 L 44 57 L 26 54 Z",iron,black)
                ctx.saveGState()
                ctx.translateBy(x:0,y:50)
                ctx.scaleBy(x:1,y:max(0.012,openness))
                let socket="M 21 -5 C 30 -4 38 -3 44 4 C 32 6 25 3 21 -5 Z"
                if !small {ctx.setShadow(offset:.zero,blur:size*0.037,color:eyes.withAlphaComponent(0.7).cgColor)}
                if small {oval(33,0,21,10,eyes)}
                else {
                    path(socket,eyes,eyes.blended(withFraction:0.28,of:.white) ?? eyes)
                    path("M 25 -3 C 33 -2 38 0 41 3 C 32 2 29 1 25 -3 Z",NSColor.white.withAlphaComponent(0.52))
                }
                ctx.restoreGState()
                path("M 17 49 L 25 55 L 43 58 L 46 65 L 34 64 L 23 69 Z",red,wine)
                path("M 17 49 L 25 55 L 43 58 L 38 60 L 24 57 Z",rgb(0xff8260),lacquer)
                path("M 23 69 L 34 64 L 44 65 L 34 67 L 26 73 Z",brass,gold)
                path("M 24 70 L 29 72 L 36 83 L 49 86 L 50 97 L 31 86 Z",lacquer,wine)
                path("M 31 82 L 49 86 L 50 90 L 34 86 Z",red,wine)
                if !small {
                    stud(26,61,1.25)
                    path("M 33 88 L 48 94 L 48 96 Z",gold)
                    path("M 21 55 L 23 64 L 26 67 L 25 69 L 22 66 Z",iron)
                }
            }
            path("M 50 44 L 55 52 L 60 60 L 56 65 L 50 63 L 44 65 L 40 60 L 45 52 Z",rim,iron)
            path("M 50 44 L 50 60 L 41 60 Z",pale,steel)
            path("M 50 44 L 59 60 L 50 60 Z",steel,iron)
            pair {
                path("M 42 60 L 47 61 L 48 64 L 44 63 Z",black)
                path("M 49 65 C 40 60 36 74 22 65 C 30 76 40 70 49 68 Z",bone,brass)
                path("M 29 69 L 39 71 L 37 82 C 34 78 31 75 29 69 Z",bone,gold)
                path("M 29 69 L 33 73 L 37 82 C 34 78 31 75 29 69 Z",bone)
                if !small {path("M 42 72 L 49 71 L 49 76 L 43 75 Z M 42 81 L 44 78 L 49 79 L 49 82 Z",sun,brass)}
            }
            if small {path("M 40 74 L 50 71 L 60 74 L 50 80 Z",sun)}
            return true
        }
    }
}

private enum KagerouIconStyle: String, CaseIterable {
    case wolf = "wolf"
    case menpo = "menpo"

    private static let key = "kagerou.iconStyle"

    static var current: KagerouIconStyle {
        get {
            guard let raw = UserDefaults.standard.string(forKey: key),
                  let style = KagerouIconStyle(rawValue: raw) else { return .wolf }
            return style
        }
        set {
            UserDefaults.standard.set(newValue.rawValue, forKey: key)
        }
    }

    var label: String {
        switch self {
        case .wolf: return "Shadow Wolf (minimal)"
        case .menpo: return "Color Menpo (classic)"
        }
    }

    var symbol: String {
        switch self {
        case .wolf: return "pawprint.fill"
        case .menpo: return "theatermasks.fill"
        }
    }
}

private enum WolfArtwork {
    static let bodyImage: NSImage? = {
        guard let url = Bundle.main.url(forResource: "ShadowWolf", withExtension: "png") else { return nil }
        return NSImage(contentsOf: url)
    }()

    static let eyesMask: CGImage? = {
        guard let url = Bundle.main.url(forResource: "ShadowWolfEyes", withExtension: "png"),
              let img = NSImage(contentsOf: url) else { return nil }
        var rect = NSRect(origin: .zero, size: img.size)
        return img.cgImage(forProposedRect: &rect, context: nil, hints: nil)
    }()

    static func icon(size: CGFloat) -> NSImage {
        let img = NSImage(size: NSSize(width: size, height: size), flipped: false) { rect in
            if let body = bodyImage {
                body.draw(in: rect, from: .zero, operation: .sourceOver, fraction: 1.0)
                return true
            }
            return false
        }
        img.isTemplate = false
        return img
    }
}

private enum Watcher: String, CaseIterable {
    case offline = "Offline", loading = "Loading", idle = "Ready"
    case generating = "Generating", switching = "Switching", error = "Engine error"

    // Render the base artwork once per style. Only the eye layer animates.
    static let menpoSymbol = MenpoArtwork.icon(size: 22, eyes: .clear)
    static let wolfSymbol = WolfArtwork.icon(size: 22)
    static var symbol: NSImage {
        KagerouIconStyle.current == .wolf ? wolfSymbol : menpoSymbol
    }

    func image(at t: Double, awakening: Bool = false, blink: Double = 10) -> NSImage {
        let style = KagerouIconStyle.current
        let sz = Watcher.symbol.size
        if style == .wolf, let mask = WolfArtwork.eyesMask {
            var light = 1.0, open = 1.0
            let color: NSColor
            switch self {
            case .offline:
                color = .lightGray
                light = 0.55
                open = 0.35
            case .loading:
                color = NSColor(srgbRed: 1, green: 0.78, blue: 0.14, alpha: 1)
                light = 0.72 - 0.28 * cos(t * 2.5)
                open = min(1, 0.25 + t * 0.65)
            case .idle:
                color = NSColor(srgbRed: 0.10, green: 0.96, blue: 0.46, alpha: 1)
                open = min(1, abs(blink) / 0.105, awakening ? 0.12 + t * 1.1 : 1)
            case .generating:
                color = NSColor(srgbRed: 0.96, green: 0.16, blue: 0.18, alpha: 1)
                light = 0.85 + 0.15 * cos(t * 7)
            case .switching:
                color = NSColor(srgbRed: 1, green: 0.48, blue: 0.08, alpha: 1)
                light = 0.75 + 0.25 * cos(t * 5)
            case .error:
                color = .red
                let phase = t.truncatingRemainder(dividingBy: 2.3)
                open = min(1, min(abs(phase - 0.2), abs(phase - 0.53)) / 0.12)
            }
            let intensity = light * min(1, open * 3)
            return NSImage(size: sz, flipped: false) { rect in
                guard let ctx = NSGraphicsContext.current?.cgContext else { return false }
                ctx.saveGState()
                defer { ctx.restoreGState() }
                if self != .offline {
                    ctx.setShadow(offset: .zero, blur: 2.0, color: color.withAlphaComponent(0.9 * intensity).cgColor)
                }
                ctx.clip(to: rect, mask: mask)
                ctx.setFillColor(color.withAlphaComponent(intensity).cgColor)
                ctx.fill(rect)
                return true
            }
        }
        return NSImage(size: sz, flipped: true) { _ in
            guard let ctx = NSGraphicsContext.current?.cgContext else { return false }
            for side in [1.0, -1.0] {
                ctx.saveGState()
                defer { ctx.restoreGState() }
                if side < 0 { ctx.translateBy(x: sz.width, y: 0); ctx.scaleBy(x: -1, y: 1) }
                var light = 1.0, open = 1.0
                let color: NSColor
                switch self {
                case .offline:
                    color = .lightGray
                    light = 0.55
                    open = 0.42
                case .loading:
                    color = NSColor(srgbRed: 1, green: 0.78, blue: 0.14, alpha: 1)
                    light = 0.65 - 0.35*cos(t*2.5)
                    open = min(1, 0.2 + t*0.65)
                case .idle:
                    color = NSColor(srgbRed: 0.10, green: 0.96, blue: 0.46, alpha: 1)
                    open = min(1, abs(blink)/0.105, awakening ? 0.12+t*1.1 : 1)
                case .generating:
                    color = NSColor(srgbRed: 0.96, green: 0.16, blue: 0.18, alpha: 1)
                    light = 0.80 + 0.20*cos(t*7)
                case .switching:
                    color = NSColor(srgbRed: 1, green: 0.48, blue: 0.08, alpha: 1)
                    light = 0.61 + side*0.39*cos(t*5)
                case .error:
                    color = .red
                    let phase = t.truncatingRemainder(dividingBy: 2.3)
                    open = min(1, min(abs(phase-0.2), abs(phase-0.53))/0.12)
                }
                let scale = sz.width / 100
                ctx.scaleBy(x: scale, y: scale)
                let intensity = light * min(1, open * 4)
                // Match the 22-point Menpō eye sockets in the 100-unit drawing.
                ctx.translateBy(x: 0, y: 50)
                ctx.scaleBy(x: 1, y: max(0.02, open))
                if self != .offline {
                    ctx.setShadow(offset: .zero, blur: 2.2, color: color.withAlphaComponent(0.9 * intensity).cgColor)
                }
                ctx.setFillColor(color.withAlphaComponent(intensity).cgColor)
                ctx.fillEllipse(in: CGRect(x: 21, y: -6, width: 24, height: 12))
                if self != .offline {
                    ctx.setShadow(offset: .zero, blur: 0, color: nil)
                    ctx.setFillColor(NSColor.white.withAlphaComponent(0.48 * intensity).cgColor)
                    ctx.fillEllipse(in: CGRect(x: 26, y: -2.5, width: 14, height: 5))
                }
            }
            return true
        }
    }
}

private final class WatcherEyes: NSImageView {
    override func hitTest(_ point: NSPoint) -> NSView? { nil }
}

private enum KagerouProfile: String, CaseIterable {
    case speed = "speed"
    case balanced = "balanced"
    case reasoning = "reasoning"
    case longContext = "long_context"

    var label: String {
        switch self {
        case .speed: return "Speed (no thinking)"
        case .balanced: return "Balanced (low reasoning)"
        case .reasoning: return "Reasoning (high)"
        case .longContext: return "Long Context (1M + cache)"
        }
    }

    var symbol: String {
        switch self {
        case .speed: return "bolt.fill"
        case .balanced: return "slider.horizontal.3"
        case .reasoning: return "brain"
        case .longContext: return "doc.text.magnifyingglass"
        }
    }
}

private struct KagerouRecipe {
    let tierName: String
    let tierFlags: [String]
    let profileFlags: [String: [String]]

    static func systemRAMGB() -> Int {
        Int(Double(ProcessInfo.processInfo.physicalMemory) / (1024 * 1024 * 1024) + 0.5)
    }

    static func load() -> KagerouRecipe {
        let ramGB = systemRAMGB()
        if let url = Bundle.main.url(forResource: "recipes", withExtension: "json"),
           let data = try? Data(contentsOf: url),
           let root = try? JSONSerialization.jsonObject(with: data) as? [String: Any] {
            var pFlags: [String: [String]] = [:]
            if let profiles = root["profiles"] as? [String: [String: Any]] {
                for (k, v) in profiles {
                    if let arr = v["extra_flags"] as? [String] { pFlags[k] = arr }
                }
            }
            if let tiers = root["memory_tiers"] as? [String: [String: Any]] {
                for (name, tier) in tiers {
                    let lo = tier["min_ram_gb"] as? Int ?? 0
                    let hi = tier["max_ram_gb"] as? Int ?? Int.max
                    if ramGB >= lo && ramGB <= hi, let flags = tier["flags"] as? [String] {
                        return KagerouRecipe(tierName: name, tierFlags: flags, profileFlags: pFlags)
                    }
                }
            }
        }
        return KagerouRecipe(
            tierName: "\(ramGB)gb_fallback",
            tierFlags: ["--max-memory=44G", "--max-context=1048576", "--ple-memory=off",
                        "--kv-format=nvfp4", "--state-format=bf16", "--persistent-cache",
                        "--idle-release=off"],
            profileFlags: [
                "speed": ["--default-reasoning-effort=none"],
                "balanced": ["--default-reasoning-effort=low"],
                "reasoning": ["--default-reasoning-effort=high"],
                "long_context": ["--default-reasoning-effort=none", "--persistent-cache"]
            ]
        )
    }
}

final class StatusController: NSObject, NSApplicationDelegate, NSWindowDelegate {
    private let item = NSStatusBar.system.statusItem(withLength: 32)
    private let worker = DispatchQueue(label: "com.randy.qwen4status.commands")
    private let home = FileManager.default.homeDirectoryForCurrentUser

    private var panel: NSPanel!
    private var scrollView: NSScrollView!
    private var docView: FlipView!
    private var globalMonitor: Any?
    private var localMonitor: Any?

    private var ready = false
    private var busy = false
    private var refreshing = false
    private var expanded = false
    private var perf = Perf()
    private var rawMetrics = ""

    private var panelArtView: NSView?
    private var headerTitle: NSTextField?
    private var headerSubtitle: NSTextField?
    private var headerDot: NSView?
    private var valueLabels: [String: NSTextField] = [:]
    private var checkmarks: [String: NSImageView] = [:]

    private var localmodel: String { home.appendingPathComponent("bin/localmodel").path }
    private var fablePlist: URL { home.appendingPathComponent("Library/LaunchAgents/com.randy.splash-fable.plist") }
    private let recipe = KagerouRecipe.load()
    private static var testMode: Bool { FileManager.default.fileExists(atPath: NSHomeDirectory() + "/Library/Application Support/LocalModels/inkling-test-active") }
    private static var activePort: Int { testMode ? 8090 : 8088 }
    private var splashURL: String { "http://127.0.0.1:\(Self.activePort)/v1" }
    private let panelWidth: CGFloat = 440

    func applicationDidFinishLaunching(_ notification: Notification) {
        if let button = item.button {
            button.imagePosition = .imageOnly
            button.imageScaling = .scaleNone
            button.image = Watcher.symbol
            eyes.frame = button.bounds
            eyes.autoresizingMask = [.width, .height]
            eyes.imageScaling = .scaleNone
            eyes.setAccessibilityElement(false)
            button.addSubview(eyes)
            button.action = #selector(togglePanel)
            button.target = self
        }
        setupPanel()
        show(.offline)
        refresh()
        Timer.scheduledTimer(withTimeInterval: 0.6, repeats: true) { [weak self] _ in self?.refresh() }
    }

    // MARK: Panel setup

    private func setupPanel() {
        let panel = NSPanel(contentRect: NSRect(x: 0, y: 0, width: panelWidth, height: 600),
                            styleMask: [.borderless], backing: .buffered, defer: true)
        panel.backgroundColor = .clear
        panel.isOpaque = false
        panel.hasShadow = true
        panel.level = .popUpMenu
        panel.collectionBehavior = [.canJoinAllSpaces, .transient]
        panel.hidesOnDeactivate = false
        panel.appearance = NSAppearance(named: .darkAqua)
        panel.delegate = self

        let root = NSView(frame: panel.contentView!.bounds)
        root.autoresizingMask = [.width, .height]
        root.wantsLayer = true
        root.layer?.cornerRadius = 14
        root.layer?.masksToBounds = true
        root.layer?.borderWidth = 1
        root.layer?.borderColor = NSColor.white.withAlphaComponent(0.09).cgColor

        let vibrancy = NSVisualEffectView(frame: root.bounds)
        vibrancy.autoresizingMask = [.width, .height]
        vibrancy.material = .menu
        vibrancy.blendingMode = .behindWindow
        vibrancy.state = .active
        root.addSubview(vibrancy)

        let scroll = NSScrollView(frame: root.bounds)
        scroll.autoresizingMask = [.width, .height]
        scroll.borderType = .noBorder
        scroll.drawsBackground = false
        scroll.hasVerticalScroller = false
        scroll.scrollerStyle = .overlay
        root.addSubview(scroll)

        let doc = FlipView(frame: NSRect(x: 0, y: 0, width: panelWidth, height: 600))
        scroll.documentView = doc

        panel.contentView = root
        self.panel = panel
        self.scrollView = scroll
        self.docView = doc
    }

    // MARK: Panel open/close + positioning

    @objc private func togglePanel() {
        if panel.isVisible { closePanel() } else { openPanel() }
    }

    /// Anchor the panel directly under the status item: right edge aligned to
    /// the icon, top just below the menu bar.
    private func positionPanel(_ contentH: CGFloat) {
        guard let button = item.button, let window = button.window,
              let screen = window.screen ?? NSScreen.main else { return }
        let wf = window.frame
        let bf = button.frame
        let sr = NSRect(x: wf.minX + bf.minX, y: wf.minY + bf.minY, width: bf.width, height: bf.height)
        let visible = screen.visibleFrame
        let panelH = min(contentH, visible.height - 12)
        var x = sr.maxX - panelWidth
        x = min(max(x, visible.minX + 6), visible.maxX - panelWidth - 6)
        let y = max(visible.minY + 6, sr.minY - panelH - 6)
        panel.setFrame(NSRect(x: x, y: y, width: panelWidth, height: panelH), display: true)
        scrollView.hasVerticalScroller = contentH > panelH
    }

    private func openPanel() {
        if ready, !rawMetrics.isEmpty { perf = parsePerf(rawMetrics) }
        let contentH = buildContent()
        positionPanel(contentH)
        panel.makeKeyAndOrderFront(nil)
        installMonitors()
        refresh()
    }

    private func relayoutPanel() {
        let contentH = buildContent()
        positionPanel(contentH)
    }

    private func closePanel() {
        guard panel.isVisible else { return }
        panel.orderOut(nil)
        removeMonitors()
    }

    private func installMonitors() {
        removeMonitors()
        globalMonitor = NSEvent.addGlobalMonitorForEvents(matching: [.leftMouseDown, .rightMouseDown]) { [weak self] _ in
            self?.closePanel()
        }
        localMonitor = NSEvent.addLocalMonitorForEvents(matching: [.keyDown]) { [weak self] event in
            guard let self, self.panel.isVisible else { return event }
            if event.keyCode == 53 { self.closePanel(); return nil }
            if event.modifierFlags.contains(.command) {
                switch event.keyCode {
                case 15: self.refresh(); return nil          // Cmd+R
                case 37: self.closePanel(); self.openLogs(); return nil  // Cmd+L
                case 12: NSApp.terminate(nil); return nil    // Cmd+Q
                default: break
                }
            }
            return event
        }
    }

    private func removeMonitors() {
        if let m = globalMonitor { NSEvent.removeMonitor(m); globalMonitor = nil }
        if let m = localMonitor { NSEvent.removeMonitor(m); localMonitor = nil }
    }

    func windowDidResignKey(_ notification: Notification) {
        closePanel()
    }

    // MARK: Content building

    private func label(_ text: String, _ frame: NSRect, _ font: NSFont, _ color: NSColor) -> NSTextField {
        let f = NSTextField(labelWithString: text)
        f.font = font
        f.textColor = color
        f.frame = frame
        f.lineBreakMode = .byTruncatingTail
        f.maximumNumberOfLines = 1
        return f
    }

    private func glyphImage(_ name: String, _ size: CGFloat = 13) -> NSImage? {
        guard let image = NSImage(systemSymbolName: name, accessibilityDescription: nil) else { return nil }
        return image.withSymbolConfiguration(.init(pointSize: size, weight: .regular))
    }

    private func actionRow(title: String, symbol: String?, shortcut: String?, checkID: String?, atY y: CGFloat, in doc: NSView) -> RowView {
        let row = RowView(frame: NSRect(x: 8, y: y, width: panelWidth - 16, height: 32))
        if let symbol, let img = glyphImage(symbol) {
            let iv = NSImageView(image: img)
            iv.contentTintColor = .white.withAlphaComponent(0.91)
            iv.frame = NSRect(x: 10, y: 8, width: 16, height: 16)
            row.addSubview(iv)
        }
        row.addSubview(label(title, NSRect(x: 34, y: 7, width: 220, height: 18),
                             .systemFont(ofSize: 12.5, weight: .regular), .white))
        if let shortcut {
            let s = label(shortcut, NSRect(x: panelWidth - 16 - 56, y: 7, width: 44, height: 18),
                          .systemFont(ofSize: 11, weight: .regular), .init(white: 1, alpha: 0.84))
            s.alignment = .right
            row.addSubview(s)
        }
        if let checkID, let img = glyphImage("checkmark", 12) {
            let iv = NSImageView(image: img)
            iv.contentTintColor = .labelColor
            iv.frame = NSRect(x: panelWidth - 16 - 30, y: 9, width: 14, height: 14)
            iv.isHidden = selectedID() != checkID
            row.addSubview(iv)
            checkmarks[checkID] = iv
        }
        doc.addSubview(row)
        return row
    }

    private func buildContent() -> CGFloat {
        let doc = docView!
        doc.subviews.forEach { $0.removeFromSuperview() }
        valueLabels.removeAll()
        checkmarks.removeAll()

        let W = panelWidth
        let pad: CGFloat = 16
        var y: CGFloat = 0

        // --- Artistic header -------------------------------------------------
        let artH: CGFloat = 234
        let titleX: CGFloat = 154
        // Artwork spans the full panel height, faintly, behind everything.
        let art = ArtView(frame: NSRect(x: 0, y: 0, width: W, height: 600))
        doc.addSubview(art)
        panelArtView = art
        // Big running-model title over the art.
        let bigTitle = label(ready ? title(for: selectedID()) : "No Server Running",
                             NSRect(x: titleX, y: artH - 80, width: W - titleX - pad, height: 32),
                             .systemFont(ofSize: 24, weight: .bold), .white)
        let shadow = NSShadow()
        shadow.shadowColor = NSColor.black.withAlphaComponent(0.55)
        shadow.shadowBlurRadius = 6
        shadow.shadowOffset = NSSize(width: 0, height: -1)
        bigTitle.shadow = shadow
        bigTitle.font = .systemFont(ofSize: selectedID() == "inkling-test" ? 18 : 24, weight: .bold)
        doc.addSubview(bigTitle)
        headerTitle = bigTitle

        let hDot = NSView(frame: NSRect(x: titleX, y: artH - 42, width: 7, height: 7))
        hDot.wantsLayer = true
        hDot.layer?.cornerRadius = 3.5
        hDot.layer?.backgroundColor = (ready ? NSColor.systemGreen : NSColor.systemGray).cgColor
        doc.addSubview(hDot)
        headerDot = hDot

        let hSub = label("Running", NSRect(x: titleX + 12, y: artH - 46, width: W - titleX - 12 - pad, height: 16),
                         .systemFont(ofSize: 11.5, weight: .medium), .white.withAlphaComponent(0.91))
        doc.addSubview(hSub)
        headerSubtitle = hSub
        y = artH + 6

        func hairline() {
            let line = NSView(frame: NSRect(x: pad, y: y + 7, width: W - pad * 2, height: 1))
            line.wantsLayer = true
            line.layer?.backgroundColor = NSColor.white.withAlphaComponent(0.07).cgColor
            doc.addSubview(line)
            y += 15
        }

        func sectionLabel(_ text: String) {
            doc.addSubview(label(text.uppercased(), NSRect(x: pad + 2, y: y + 2, width: W - pad * 2, height: 16),
                                 .systemFont(ofSize: 10.5, weight: .semibold), .init(white: 1, alpha: 0.84)))
            y += 22
        }

        // --- Live performance grid ------------------------------------------
        sectionLabel("Live performance")

        let colW = (W - pad * 2 - 16) / 3
        let cellH: CGFloat = 42
        let cells: [(key: String, label: String)] = [
            ("decode", "Decode"), ("prefill", "Prefill"), ("ttft", "TTFT P50"),
            ("itl", "ITL P50"), ("draft", "Draft accepted"), ("cachehit", "Cache hit"),
            ("reused", "Cache reused"), ("requests", "Requests done"), ("output", "Output tokens"),
            ("weights", "Weights"), ("kv", "KV cache"), ("thermal", "Thermal"),
            ("memory", "Memory pressure"), ("disk", "Disk cache")
        ]
        var i = 0
        while i < cells.count {
            for col in 0..<3 {
                guard i + col < cells.count else { break }
                let cell = cells[i + col]
                let x = pad + CGFloat(col) * (colW + 8)
                doc.addSubview(label(cell.label.uppercased(), NSRect(x: x, y: y, width: colW, height: 12),
                                     .systemFont(ofSize: 9.5, weight: .semibold), .init(white: 1, alpha: 0.84)))
                let val = label("—", NSRect(x: x, y: y + 13, width: colW, height: 20),
                                .monospacedDigitSystemFont(ofSize: 13.5, weight: .semibold), .white)
                doc.addSubview(val)
                valueLabels[cell.key] = val
            }
            y += cellH
            i += 3
        }

        hairline()

        // --- Disclosure: everything selectable ------------------------------
        let disc = actionRow(title: "Models & Options",
                             symbol: expanded ? "chevron.down" : "chevron.right",
                             shortcut: nil, checkID: nil, atY: y, in: doc)
        disc.onClick = { [weak self] in
            guard let self else { return }
            self.expanded.toggle()
            self.relayoutPanel()
        }
        y += 32

        if expanded {
            let copyRow = actionRow(title: "Copy OpenAI URL (:\(Self.activePort)/v1)", symbol: "link", shortcut: nil, checkID: nil, atY: y, in: doc)
            copyRow.onClick = { [weak self] in self?.copySplash(); self?.closePanel() }
            y += 32

            sectionLabel("Profile · \(KagerouRecipe.systemRAMGB()) GB Auto-Tuned")

            for profile in KagerouProfile.allCases {
                let pRow = actionRow(title: profile.label, symbol: profile.symbol, shortcut: nil,
                                     checkID: "profile:" + profile.rawValue, atY: y, in: doc)
                pRow.onClick = { [weak self] in
                    self?.closePanel()
                    self?.applyProfile(profile)
                }
                y += 32
            }

            sectionLabel("Menu Bar Icon")

            for style in KagerouIconStyle.allCases {
                let sRow = actionRow(title: style.label, symbol: style.symbol, shortcut: nil,
                                     checkID: "icon:" + style.rawValue, atY: y, in: doc)
                sRow.onClick = { [weak self] in
                    KagerouIconStyle.current = style
                    self?.item.button?.image = Watcher.symbol
                    self?.frame()
                    self?.applyPerf()
                }
                y += 32
            }

            sectionLabel("Splash-M1")

            let fableRow = actionRow(title: "Fable-5 35B", symbol: "cpu", shortcut: nil, checkID: "fable", atY: y, in: doc)
            fableRow.onClick = { [weak self] in self?.closePanel(); self?.perform(["switch", "fable"]) }
            y += 32
            let qwenProfile = home.appendingPathComponent("Library/Application Support/LocalModels/LaunchAgents/com.randy.splash-qwen4.plist")
            if FileManager.default.fileExists(atPath: qwenProfile.path) {
                let qwenRow = actionRow(title: "Qwen4 35B", symbol: "cpu", shortcut: nil, checkID: "qwen4", atY: y, in: doc)
                qwenRow.onClick = { [weak self] in self?.closePanel(); self?.perform(["switch", "qwen4"]) }
                y += 32
            }

            hairline()

            let stopRow = actionRow(title: "Stop Server", symbol: "power", shortcut: nil, checkID: nil, atY: y, in: doc)
            stopRow.onClick = { [weak self] in self?.closePanel(); self?.perform(["stop"]) }
            if !ready { stopRow.onClick = nil }
            y += 32

            let refreshRow = actionRow(title: "Refresh", symbol: "arrow.clockwise", shortcut: "⌘R", checkID: nil, atY: y, in: doc)
            refreshRow.onClick = { [weak self] in self?.refresh() }
            y += 32

            let logsRow = actionRow(title: "Open Logs", symbol: "folder", shortcut: "⌘L", checkID: nil, atY: y, in: doc)
            logsRow.onClick = { [weak self] in self?.closePanel(); self?.openLogs() }
            y += 32

            hairline()

            let quitRow = actionRow(title: "Quit", symbol: nil, shortcut: "⌘Q", checkID: nil, atY: y, in: doc)
            quitRow.onClick = { NSApp.terminate(nil) }
            y += 32
        }

        y += pad
        panelArtView?.frame = NSRect(x: 0, y: 0, width: W, height: y)
        doc.frame = NSRect(x: 0, y: 0, width: W, height: y)
        applyPerf()
        return y
    }

    // MARK: Live values

    private func applyPerf() {
        headerTitle?.stringValue = ready ? title(for: selectedID()) : "No Server Running"
        if ready, let tps = perf.decodeTPS {
            let s = NSMutableAttributedString(string: "Running · ", attributes: [
                .foregroundColor: NSColor.white.withAlphaComponent(0.91),
                .font: NSFont.systemFont(ofSize: 11.5, weight: .medium)
            ])
            s.append(NSAttributedString(string: "\(fmtRate(tps)) tok/s decode", attributes: [
                .foregroundColor: NSColor.white,
                .font: NSFont.systemFont(ofSize: 11.5, weight: .semibold)
            ]))
            headerSubtitle?.attributedStringValue = s
        } else if ready {
            headerSubtitle?.stringValue = "Running · 127.0.0.1:\(Self.activePort)/v1"
        } else {
            headerSubtitle?.stringValue = "Server off · 127.0.0.1:\(Self.activePort)"
        }
        headerDot?.layer?.backgroundColor = (ready ? NSColor.systemGreen : NSColor.systemGray).cgColor
        let activeProf = "profile:" + activeProfile().rawValue
        let activeIcon = "icon:" + KagerouIconStyle.current.rawValue
        for (id, iv) in checkmarks {
            if id.hasPrefix("profile:") {
                iv.isHidden = id != activeProf
            } else if id.hasPrefix("icon:") {
                iv.isHidden = id != activeIcon
            } else {
                iv.isHidden = selectedID() != id
            }
        }

        func set(_ key: String, _ value: String) { valueLabels[key]?.stringValue = value }
        set("decode", perf.decodeTPS.map { "\(fmtRate($0)) tok/s" } ?? "—")
        set("prefill", perf.prefillTPS.map { "\(fmtRate($0)) tok/s" } ?? "—")
        set("ttft", fmtMs(perf.ttftP50))
        set("itl", fmtMs(perf.itlP50))
        set("draft", fmtPct(perf.draftRatio))
        set("cachehit", fmtPct(perf.cacheHitRatio))
        set("reused", perf.cacheReused.map { "\(fmtTokens($0)) tok" } ?? "—")
        if let done = perf.requestsDone {
            let failed = perf.requestsFailed ?? 0
            set("requests", failed > 0 ? "\(fmtCount(done)) done · \(fmtCount(failed)) failed" : "\(fmtCount(done)) done")
        } else {
            set("requests", "—")
        }
        set("output", fmtCount(perf.outputTokens))
        set("weights", fmtGB(perf.fixedCurrent))
        set("kv", fmtGB(perf.kvCurrent))
        set("thermal", perf.thermalState ?? "—")
        set("memory", perf.memoryPressure ?? "—")
        if let used = perf.diskUsed, let limit = perf.diskLimit {
            set("disk", "\(fmtGB(used).replacingOccurrences(of: " GB", with: "")) / \(fmtGB(limit))")
        } else {
            set("disk", fmtGB(perf.diskUsed))
        }
    }

    // MARK: State + polling

    private func selectedID() -> String {
        if Self.testMode { return "inkling-test" }
        let file = home.appendingPathComponent("Library/Application Support/LocalModels/selected")
        let raw = (try? String(contentsOfFile: file.path, encoding: .utf8))?
            .trimmingCharacters(in: .whitespacesAndNewlines) ?? "fable"
        return ["fable", "qwen4", "muse"].contains(raw) ? raw : "fable"
    }

    private func title(for id: String) -> String {
        switch id {
        case "inkling-test":
            let file = home.appendingPathComponent("Library/Application Support/LocalModels/inkling-test-active")
            let name = (try? String(contentsOf: file, encoding: .utf8))?.trimmingCharacters(in: .whitespacesAndNewlines)
            return (name?.isEmpty == false ? name! : "Test model") + " · Testing"
        case "fable": return "Fable-5 35B"
        case "muse": return "Muse Glimmer 1.5 30B"
        default: return "Qwen4 35B"
        }
    }

    private let eyes = WatcherEyes()
    private var watcher: Watcher = .offline
    private var since = ProcessInfo.processInfo.systemUptime
    private var blinkAt = Double.infinity
    private var awakening = false
    private var frameTimer: Timer?
    private var loadStart: Double?
    private var switchUntil = 0.0
    private var failureUntil = 0.0
    private var revision = 0
    private var previousFailed: Double?

    private func show(_ state: Watcher) {
        if state != watcher || eyes.image == nil {
            awakening = state == .idle && [.offline, .loading, .switching].contains(watcher)
            watcher = state
            since = ProcessInfo.processInfo.systemUptime
            blinkAt = since + Double.random(in: 6...13)
            frameTimer?.invalidate()
            frame()
        }
        var description = "Kagerou · " + state.rawValue
        if ready {
            description += " · " + title(for: selectedID())
            if let rate = perf.decodeTPS { description += " · " + fmtRate(rate) + " tok/s" }
        }
        item.button?.toolTip = description
        item.button?.setAccessibilityLabel(description)
    }

    private func frame() {
        let now = ProcessInfo.processInfo.systemUptime
        let elapsed = now - since
        let reduced = NSWorkspace.shared.accessibilityDisplayShouldReduceMotion
        eyes.image = watcher.image(at: reduced ? 1.2 : elapsed, awakening: awakening,
                                          blink: reduced ? 10 : now - blinkAt)
        guard !reduced, watcher != .offline else { return }
        var delay = 1.0 / 30
        if watcher == .idle {
            if now > blinkAt + 0.11 { blinkAt = now + Double.random(in: 6...13) }
            if !awakening || elapsed > 0.85 { delay = max(delay, blinkAt - now - 0.11) }
        } else if watcher == .loading { delay = 1.0 / 20 }
        let timer = Timer(timeInterval: delay, repeats: false) { [weak self] _ in self?.frame() }
        frameTimer = timer
        RunLoop.main.add(timer, forMode: .common)
    }

    private static func fetch(_ path: String) async -> (Int, String) {
        let url = URL(string: "http://127.0.0.1:\(activePort)/" + path)!
        let request = URLRequest(url: url, cachePolicy: .reloadIgnoringLocalCacheData, timeoutInterval: 2)
        guard let (data, response) = try? await URLSession.shared.data(for: request),
              let http = response as? HTTPURLResponse else { return (0, "") }
        return (http.statusCode, String(decoding: data, as: UTF8.self))
    }

    private static func probe(_ model: String, full: Bool) async -> (Bool, Perf?, String, Bool, Bool) {
        async let metrics = fetch("metrics")
        let health = await fetch("ready")
        let (status, text) = await metrics
        if health.0 == 200 {
            let valid = status == 200 && text.contains("splash_frontend_active ")
            return (true, valid ? parsePerf(text, full: full) : nil, text, false, false)
        }
        // A newly launched engine can spend time mapping weights before it listens.
        let job = try? run("/bin/launchctl", ["list", "com.randy.splash-" + model])
        let loading = job?.contains("\"PID\"") == true || health.1.lowercased().contains("loading")
        let fault = (health.0 != 0 && health.0 != 503) || (job != nil && !loading)
        return (false, nil, "", fault, loading)
    }

    private func refresh() {
        guard !refreshing, !busy else { return }
        refreshing = true
        let full = panel.isVisible
        let ticket = revision
        let model = selectedID()
        Task { @MainActor in
            let (ok, snapshot, metrics, fault, loading) = await Self.probe(model, full: full)
            refreshing = false
            guard ticket == revision else { return }
            ready = ok
            if panel.isVisible && !full && snapshot != nil {
                perf = parsePerf(metrics)
            } else if full || !ok || snapshot == nil {
                perf = snapshot ?? Perf()
            } else {
                perf.decodeTPS = snapshot?.decodeTPS
            }
            rawMetrics = metrics
            let now = ProcessInfo.processInfo.systemUptime
            if let failed = snapshot?.requestsFailed, let old = previousFailed, failed > old {
                failureUntil = now + 3
            }
            previousFailed = snapshot?.requestsFailed
            if ok {
                loadStart = nil
                switchUntil = 0
                if snapshot == nil || now < failureUntil { show(.error) }
                else if snapshot?.generating == true { show(.generating) }
                else { show(.idle) }
            } else if fault || now < failureUntil {
                show(.error)
            } else if now < switchUntil {
                show(.switching)
            } else if loading {
                if loadStart == nil { loadStart = now }
                show(now - (loadStart ?? now) > (model == "muse" ? 900 : 180) ? .error : .loading)
            } else {
                loadStart = nil
                show(.offline)
            }
            if panel.isVisible { applyPerf() }
        }
    }

    private func perform(_ arguments: [String]) {
        guard !busy else { return }
        busy = true
        revision += 1
        previousFailed = nil
        loadStart = nil
        failureUntil = 0
        let changing = arguments.first == "switch" && ready
        show(changing ? .switching : arguments.first == "stop" ? .offline : .loading)
        worker.async {
            let success = (try? run(self.localmodel, arguments)) != nil
            DispatchQueue.main.async {
                self.busy = false
                let now = ProcessInfo.processInfo.systemUptime
                self.switchUntil = changing ? now + 1.5 : 0
                if !success { self.failureUntil = now + 5; self.show(.error) }
                self.refresh()
            }
        }
    }

    // MARK: Actions

    private func activeProfile() -> KagerouProfile {
        guard let data = try? Data(contentsOf: fablePlist),
              let plist = try? PropertyListSerialization.propertyList(from: data, format: nil) as? [String: Any],
              let args = plist["ProgramArguments"] as? [String] else {
            return .speed
        }
        if let idx = args.firstIndex(of: "--default-reasoning-effort"), idx + 1 < args.count {
            let eff = args[idx + 1]
            if eff == "low" { return .balanced }
            if eff == "high" || eff == "xhigh" { return .reasoning }
        }
        if args.contains("--persistent-cache") && args.contains("1048576") {
            return .longContext
        }
        return .speed
    }

    private func splitFlags(_ rawFlags: [String]) -> [(String, String?)] {
        rawFlags.map { flag in
            if let eq = flag.firstIndex(of: "=") {
                return (String(flag[..<eq]), String(flag[flag.index(after: eq)...]))
            }
            return (flag, nil)
        }
    }

    private func applyProfile(_ profile: KagerouProfile) {
        guard !busy else { return }
        busy = true
        revision += 1
        previousFailed = nil
        loadStart = nil
        failureUntil = 0
        show(.switching)
        worker.async {
            let ok = self.writeProfilePlist(profile)
            DispatchQueue.main.async {
                self.busy = false
                let now = ProcessInfo.processInfo.systemUptime
                self.switchUntil = ok ? now + 2.0 : 0
                if !ok { self.failureUntil = now + 5; self.show(.error) }
                self.refresh()
            }
        }
    }

    private func writeProfilePlist(_ profile: KagerouProfile) -> Bool {
        let url = fablePlist
        guard let data = try? Data(contentsOf: url),
              var plist = try? PropertyListSerialization.propertyList(from: data, options: .mutableContainers, format: nil) as? [String: Any],
              var args = plist["ProgramArguments"] as? [String] else {
            return false
        }
        let managed = splitFlags(recipe.tierFlags + (recipe.profileFlags[profile.rawValue] ?? []))
        for (flag, value) in managed {
            if let idx = args.firstIndex(of: flag) {
                if let value = value, idx + 1 < args.count {
                    args[idx + 1] = value
                }
            } else {
                args.append(flag)
                if let value = value { args.append(value) }
            }
        }
        plist["ProgramArguments"] = args
        guard let out = try? PropertyListSerialization.data(fromPropertyList: plist, format: .xml, options: 0) else {
            return false
        }
        do {
            try out.write(to: url, options: .atomic)
        } catch {
            return false
        }
        let target = "gui/\(getuid())/com.randy.splash-fable"
        return (try? run("/bin/launchctl", ["kickstart", "-k", target])) != nil
    }

    private func copySplash() {
        NSPasteboard.general.clearContents()
        NSPasteboard.general.setString(splashURL, forType: .string)
    }

    private func openLogs() {
        let folder = home.appendingPathComponent("Library/Logs/splash-m1")
        NSWorkspace.shared.open(folder)
    }
}

let app = NSApplication.shared
let controller = StatusController()
app.delegate = controller
app.setActivationPolicy(.accessory)
app.run()
