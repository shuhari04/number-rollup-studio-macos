import AppKit
import SwiftUI

struct RollPreviewView: View {
    let targetInput: String
    let startInput: String
    let durationText: String
    let fontFamily: String
    let fontWeight: FontWeightOption
    let fontSizeText: String
    let spacingMode: SpacingMode
    let letterSpacingText: String
    let cyclesText: String
    let direction: RollDirection
    let easing: EasingStyle
    let staggerSpreadText: String
    let digitSpanText: String
    let staggerOrder: StaggerOrder
    let useCarryMode: Bool
    let useStepJumpMode: Bool
    let jumpStepsText: String
    let hideZeroInStepJump: Bool
    let edgeBlurWidthText: String
    let textColor: Color
    let videoWidth: Int
    let videoHeight: Int

    @State private var animationStart = Date()

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Text("Live Preview").font(.headline)
                Spacer()
                Text("\(videoWidth)x\(videoHeight)").font(.caption).foregroundStyle(.secondary)
                Button("Restart") { animationStart = Date() }
            }

            TimelineView(.animation(minimumInterval: 1.0 / 60.0, paused: false)) { timeline in
                Canvas { context, size in
                    drawCheckerboard(context: &context, size: size)

                    guard let duration = Double(durationText), duration > 0,
                          let fontSize = Double(fontSizeText), fontSize > 0,
                          let letterSpacing = Double(letterSpacingText),
                          let cycles = Int(cyclesText), cycles >= 0,
                          let jumpSteps = Int(jumpStepsText), jumpSteps > 0,
                          let staggerSpread = Double(staggerSpreadText), staggerSpread >= 0, staggerSpread <= 1,
                          let digitSpan = Double(digitSpanText), digitSpan > 0, digitSpan <= 1.5,
                          let edgeBlurWidth = Double(edgeBlurWidthText), edgeBlurWidth >= 0,
                          let target = try? NumberInputParser.parse(input: targetInput),
                          let startValue = parseStartValue(startInput) else {
                        context.draw(Text("Invalid preview parameters").font(.system(size: 14)).foregroundColor(.red), at: CGPoint(x: size.width / 2, y: size.height / 2), anchor: .center)
                        return
                    }

                    let p = timeline.date.timeIntervalSince(animationStart).truncatingRemainder(dividingBy: duration) / duration
                    let font = makeFont(family: fontFamily, weight: fontWeight, size: CGFloat(fontSize))

                    if useStepJumpMode {
                        drawStepJump(
                            context: &context,
                            size: size,
                            progress: p,
                            target: target,
                            startValue: startValue,
                            jumpSteps: jumpSteps,
                            hideZero: hideZeroInStepJump,
                            font: font,
                            spacingMode: spacingMode,
                            letterSpacing: CGFloat(letterSpacing),
                            textColor: textColor
                        )
                    } else {
                        drawRolling(
                            context: &context,
                            size: size,
                            progress: p,
                            target: target,
                            startValue: startValue,
                            cycles: cycles,
                            direction: direction,
                            easing: easing,
                            staggerSpread: staggerSpread,
                            digitSpan: digitSpan,
                            staggerOrder: staggerOrder,
                            useCarryMode: useCarryMode,
                            edgeBlurWidth: CGFloat(edgeBlurWidth),
                            font: font,
                            spacingMode: spacingMode,
                            letterSpacing: CGFloat(letterSpacing),
                            textColor: textColor
                        )
                    }
                }
                .aspectRatio(CGFloat(max(1, videoWidth)) / CGFloat(max(1, videoHeight)), contentMode: .fit)
                .frame(maxWidth: .infinity, minHeight: 170, maxHeight: 320)
            }
            .clipShape(RoundedRectangle(cornerRadius: 8))
            .overlay(RoundedRectangle(cornerRadius: 8).stroke(Color.secondary.opacity(0.2), lineWidth: 1))
        }
    }

    private func drawStepJump(
        context: inout GraphicsContext,
        size: CGSize,
        progress: Double,
        target: ParsedNumberInput,
        startValue: Double,
        jumpSteps: Int,
        hideZero: Bool,
        font: NSFont,
        spacingMode: SpacingMode,
        letterSpacing: CGFloat,
        textColor: Color
    ) {
        let eased = easing.value(at: progress)
        let value = steppedValue(start: startValue, target: target.value, progress: eased, steps: jumpSteps)
        let text = formatValue(value: value, style: target.style)
        if hideZero && shouldHideZeroText(text) { return }
        drawStaticText(context: &context, size: size, text: text, font: font, spacingMode: spacingMode, letterSpacing: letterSpacing, textColor: textColor)
    }

    private func drawRolling(
        context: inout GraphicsContext,
        size: CGSize,
        progress: Double,
        target: ParsedNumberInput,
        startValue: Double,
        cycles: Int,
        direction: RollDirection,
        easing: EasingStyle,
        staggerSpread: Double,
        digitSpan: Double,
        staggerOrder: StaggerOrder,
        useCarryMode: Bool,
        edgeBlurWidth: CGFloat,
        font: NSFont,
        spacingMode: SpacingMode,
        letterSpacing: CGFloat,
        textColor: Color
    ) {
        let style = target.style
        let scale = max(1, Int(pow(10.0, Double(style.decimalPlaces))))
        let maxInt = max(integerDigitsCount(value: startValue, decimalsScale: scale), integerDigitsCount(value: target.value, decimalsScale: scale))
        let targetDigits = digitComponents(value: target.value, decimalsScale: scale, integerDigits: maxInt, decimalPlaces: style.decimalPlaces)
        let startDigits = digitComponents(value: startValue, decimalsScale: scale, integerDigits: maxInt, decimalPlaces: style.decimalPlaces)

        let tokens = buildTokens(startDigits: startDigits, targetDigits: targetDigits, hasGrouping: style.hasGroupingSeparator, hasPercent: style.hasPercentSuffix, isNegative: style.isNegative || target.value < 0)
        let rollingCount = max(1, tokens.reduce(into: 0) { if case .rollingDigit = $1.kind { $0 += 1 } })

        let attrs: [NSAttributedString.Key: Any] = [.font: font]
        let monoDigitWidth = (0...9).map { ceil(("\($0)" as NSString).size(withAttributes: attrs).width) }.max() ?? ceil(("0" as NSString).size(withAttributes: attrs).width)

        var states: [Int: RollingState] = [:]
        var widths: [CGFloat] = []
        var totalWidth: CGFloat = 0

        for (i, token) in tokens.enumerated() {
            switch token.kind {
            case .staticChar(let c):
                let w = ceil((String(c) as NSString).size(withAttributes: attrs).width)
                widths.append(w)
                totalWidth += w
            case .rollingDigit(let s, let t, let orderLeft, let digitIdx):
                let lp: Double
                if useCarryMode {
                    lp = easing.value(at: progress)
                } else {
                    let order = staggerOrder == .leftToRight ? orderLeft : (rollingCount - 1 - orderLeft)
                    lp = staggeredProgress(global: progress, order: order, rollingCount: rollingCount, spread: staggerSpread, span: digitSpan, easing: easing)
                }
                let state = rollingState(startDigit: s, targetDigit: t, digitIndex: digitIdx, localProgress: lp, cycles: cycles, direction: direction, useCarryMode: useCarryMode, overallUp: target.value >= startValue)
                states[i] = state
                let w: CGFloat = spacingMode == .monospacedDigits ? monoDigitWidth : max(
                    ceil(("\(state.primary)" as NSString).size(withAttributes: attrs).width),
                    ceil(("\(state.secondary)" as NSString).size(withAttributes: attrs).width)
                )
                widths.append(w)
                totalWidth += w
            }
        }

        if tokens.count > 1 { totalWidth += CGFloat(tokens.count - 1) * letterSpacing }

        let lineHeight = ceil(font.ascender - font.descender + font.leading)
        let baseY = floor((size.height - lineHeight) * 0.5)
        var x = floor((size.width - totalWidth) * 0.5)

        for (i, token) in tokens.enumerated() {
            let w = widths[i]
            switch token.kind {
            case .staticChar(let c):
                context.draw(Text(String(c)).font(.custom(font.fontName, size: font.pointSize)).foregroundColor(textColor), at: CGPoint(x: x, y: baseY), anchor: .topLeading)
            case .rollingDigit:
                if let state = states[i] {
                    drawRollingDigit(context: &context, state: state, x: x, y: baseY, slotWidth: w, slotHeight: lineHeight, fontName: font.fontName, fontSize: font.pointSize, textColor: textColor, edgeBlurWidth: edgeBlurWidth)
                }
            }
            x += w + letterSpacing
        }
    }

    private func drawStaticText(
        context: inout GraphicsContext,
        size: CGSize,
        text: String,
        font: NSFont,
        spacingMode: SpacingMode,
        letterSpacing: CGFloat,
        textColor: Color
    ) {
        let chars = Array(text)
        let attrs: [NSAttributedString.Key: Any] = [.font: font]
        let mono = (0...9).map { ceil(("\($0)" as NSString).size(withAttributes: attrs).width) }.max() ?? ceil(("0" as NSString).size(withAttributes: attrs).width)

        var widths: [CGFloat] = []
        var total: CGFloat = 0
        for ch in chars {
            let w = (spacingMode == .monospacedDigits && ch.isNumber) ? mono : ceil((String(ch) as NSString).size(withAttributes: attrs).width)
            widths.append(w)
            total += w
        }
        if chars.count > 1 { total += CGFloat(chars.count - 1) * letterSpacing }

        let lineHeight = ceil(font.ascender - font.descender + font.leading)
        let baseY = floor((size.height - lineHeight) * 0.5)
        var x = floor((size.width - total) * 0.5)

        for i in chars.indices {
            context.draw(Text(String(chars[i])).font(.custom(font.fontName, size: font.pointSize)).foregroundColor(textColor), at: CGPoint(x: x, y: baseY), anchor: .topLeading)
            x += widths[i] + letterSpacing
        }
    }

    private func drawRollingDigit(
        context: inout GraphicsContext,
        state: RollingState,
        x: CGFloat,
        y: CGFloat,
        slotWidth: CGFloat,
        slotHeight: CGFloat,
        fontName: String,
        fontSize: CGFloat,
        textColor: Color,
        edgeBlurWidth: CGFloat
    ) {
        let y1 = state.up ? (y - state.offset * slotHeight) : (y + state.offset * slotHeight)
        let y2 = state.up ? (y + (1 - state.offset) * slotHeight) : (y - (1 - state.offset) * slotHeight)
        let clipRect = CGRect(x: x, y: y, width: slotWidth + 2, height: slotHeight)

        context.drawLayer { layer in
            layer.clip(to: Path(clipRect))
            layer.draw(Text("\(state.primary)").font(.custom(fontName, size: fontSize)).foregroundColor(textColor), at: CGPoint(x: x, y: y1), anchor: .topLeading)
            layer.draw(Text("\(state.secondary)").font(.custom(fontName, size: fontSize)).foregroundColor(textColor), at: CGPoint(x: x, y: y2), anchor: .topLeading)
            applyEdgeFade(on: &layer, clipRect: clipRect, edgeBlurWidth: edgeBlurWidth)
        }
    }

    private func rollingState(
        startDigit: Int,
        targetDigit: Int,
        digitIndex: Int,
        localProgress: Double,
        cycles: Int,
        direction: RollDirection,
        useCarryMode: Bool,
        overallUp: Bool
    ) -> RollingState {
        let p = min(1.0, max(0.0, localProgress))
        let value: Double
        let up: Bool

        if useCarryMode {
            let extra = max(0, digitIndex)
            if overallUp {
                let n = ((targetDigit - startDigit) % 10 + 10) % 10
                value = Double(startDigit) + p * Double(n + extra * 10)
                up = true
            } else {
                let n = ((startDigit - targetDigit) % 10 + 10) % 10
                value = Double(startDigit) - p * Double(n + extra * 10)
                up = false
            }
        } else {
            switch direction {
            case .up:
                let n = ((targetDigit - startDigit) % 10 + 10) % 10
                value = Double(startDigit) + p * Double(n + max(0, cycles) * 10)
                up = true
            case .down:
                let n = ((startDigit - targetDigit) % 10 + 10) % 10
                value = Double(startDigit) - p * Double(n + max(0, cycles) * 10)
                up = false
            }
        }

        let b = Int(floor(value))
        let f = CGFloat(value - floor(value))
        return RollingState(primary: modulo10(b), secondary: modulo10(up ? b + 1 : b - 1), offset: f, up: up)
    }

    private func buildTokens(
        startDigits: (integers: [Int], fractions: [Int]),
        targetDigits: (integers: [Int], fractions: [Int]),
        hasGrouping: Bool,
        hasPercent: Bool,
        isNegative: Bool
    ) -> [PreviewToken] {
        var arr: [PreviewToken] = []
        if isNegative { arr.append(.init(kind: .staticChar("-"))) }

        var order = 0
        for i in targetDigits.integers.indices {
            arr.append(.init(kind: .rollingDigit(start: startDigits.integers[i], target: targetDigits.integers[i], order: order, digitIndex: order)))
            order += 1
            let left = targetDigits.integers.count - i - 1
            if hasGrouping, left > 0, left % 3 == 0 { arr.append(.init(kind: .staticChar(","))) }
        }

        if !targetDigits.fractions.isEmpty {
            arr.append(.init(kind: .staticChar(".")))
            for i in targetDigits.fractions.indices {
                arr.append(.init(kind: .rollingDigit(start: startDigits.fractions[i], target: targetDigits.fractions[i], order: order, digitIndex: order)))
                order += 1
            }
        }

        if hasPercent { arr.append(.init(kind: .staticChar("%"))) }
        return arr
    }

    private func steppedValue(start: Double, target: Double, progress: Double, steps: Int) -> Double {
        let p = min(1.0, max(0.0, progress))
        let idx = min(steps, max(0, Int(floor(p * Double(steps) + 1e-9))))
        return start + (target - start) * (Double(idx) / Double(max(1, steps)))
    }

    private func shouldHideZeroText(_ text: String) -> Bool {
        let digits = text.filter { $0.isNumber }
        guard !digits.isEmpty else { return false }
        return digits.allSatisfy { $0 == "0" }
    }

    private func formatValue(value: Double, style: NumberStyleSpec) -> String {
        let f = NumberFormatter()
        f.numberStyle = .decimal
        f.usesGroupingSeparator = style.hasGroupingSeparator
        f.minimumFractionDigits = style.decimalPlaces
        f.maximumFractionDigits = style.decimalPlaces
        let core = f.string(from: NSNumber(value: value)) ?? String(format: "%.*f", style.decimalPlaces, value)
        return style.hasPercentSuffix ? core + "%" : core
    }

    private func parseStartValue(_ text: String) -> Double? {
        let t = text.trimmingCharacters(in: .whitespacesAndNewlines)
        if t.isEmpty { return 0 }
        let n = t.replacingOccurrences(of: ",", with: "").replacingOccurrences(of: "%", with: "").replacingOccurrences(of: " ", with: "")
        return Double(n)
    }

    private func integerDigitsCount(value: Double, decimalsScale: Int) -> Int {
        let scaled = Int((abs(value) * Double(decimalsScale)).rounded())
        return max(1, String(scaled / max(1, decimalsScale)).count)
    }

    private func digitComponents(value: Double, decimalsScale: Int, integerDigits: Int, decimalPlaces: Int) -> (integers: [Int], fractions: [Int]) {
        let scaled = Int((abs(value) * Double(decimalsScale)).rounded())
        let intPart = scaled / max(1, decimalsScale)
        let fracPart = scaled % max(1, decimalsScale)
        let ints = Array(repeating: 0, count: max(0, integerDigits - String(intPart).count)) + String(intPart).compactMap { Int(String($0)) }
        let fracs = decimalPlaces > 0 ? String(format: "%0*d", decimalPlaces, fracPart).compactMap { Int(String($0)) } : []
        return (ints, fracs)
    }

    private func makeFont(family: String, weight: FontWeightOption, size: CGFloat) -> NSFont {
        let d = NSFontDescriptor(fontAttributes: [.family: family, .traits: [NSFontDescriptor.TraitKey.weight: weight.descriptorWeight]])
        if let custom = NSFont(descriptor: d, size: size) { return custom }
        return NSFont.systemFont(ofSize: size, weight: nsSystemWeight(from: weight))
    }

    private func nsSystemWeight(from option: FontWeightOption) -> NSFont.Weight {
        switch option {
        case .thin: return .thin
        case .light: return .light
        case .regular: return .regular
        case .medium: return .medium
        case .semibold: return .semibold
        case .bold: return .bold
        case .black: return .black
        }
    }

    private func staggeredProgress(global: Double, order: Int, rollingCount: Int, spread: Double, span: Double, easing: EasingStyle) -> Double {
        let g = min(1.0, max(0.0, global))
        let ratio = rollingCount > 1 ? Double(order) / Double(rollingCount - 1) : 0
        return easing.value(at: (g - spread * ratio) / max(0.05, span))
    }

    private func applyEdgeFade(on layer: inout GraphicsContext, clipRect: CGRect, edgeBlurWidth: CGFloat) {
        let fade = min(max(0, edgeBlurWidth), clipRect.height * 0.49)
        guard fade > 0.5 else { return }
        layer.blendMode = .destinationOut
        layer.fill(Path(CGRect(x: clipRect.minX, y: clipRect.minY, width: clipRect.width, height: fade)), with: .linearGradient(Gradient(colors: [.black.opacity(1), .black.opacity(0)]), startPoint: CGPoint(x: clipRect.midX, y: clipRect.minY), endPoint: CGPoint(x: clipRect.midX, y: clipRect.minY + fade)))
        layer.fill(Path(CGRect(x: clipRect.minX, y: clipRect.maxY - fade, width: clipRect.width, height: fade)), with: .linearGradient(Gradient(colors: [.black.opacity(0), .black.opacity(1)]), startPoint: CGPoint(x: clipRect.midX, y: clipRect.maxY - fade), endPoint: CGPoint(x: clipRect.midX, y: clipRect.maxY)))
    }

    private func drawCheckerboard(context: inout GraphicsContext, size: CGSize) {
        let cell: CGFloat = 14
        let c1 = Color(white: 0.66)
        let c2 = Color(white: 0.61)
        var y: CGFloat = 0
        var row = 0
        while y < size.height {
            var x: CGFloat = 0
            var col = 0
            while x < size.width {
                context.fill(Path(CGRect(x: x, y: y, width: cell, height: cell)), with: .color(((row + col) % 2 == 0) ? c1 : c2))
                x += cell
                col += 1
            }
            y += cell
            row += 1
        }
    }

    private func modulo10(_ v: Int) -> Int {
        let m = v % 10
        return m >= 0 ? m : m + 10
    }
}

private struct PreviewToken {
    enum Kind {
        case staticChar(Character)
        case rollingDigit(start: Int, target: Int, order: Int, digitIndex: Int)
    }
    let kind: Kind
}

private struct RollingState {
    let primary: Int
    let secondary: Int
    let offset: CGFloat
    let up: Bool
}
