import AppKit
import AVFoundation
import Foundation

final class RollVideoRenderer {
    enum RenderError: LocalizedError {
        case unableToCreateWriter
        case unableToCreatePixelBuffer
        case writeFailed(String)

        var errorDescription: String? {
            switch self {
            case .unableToCreateWriter: return "无法创建视频写入器。"
            case .unableToCreatePixelBuffer: return "无法创建像素缓冲区。"
            case .writeFailed(let msg): return "导出失败：\(msg)"
            }
        }
    }

    private struct GlyphToken {
        enum Kind {
            case staticChar(Character)
            case rollingDigit(start: Int, target: Int, order: Int, digitIndex: Int)
        }
        let kind: Kind
    }

    func render(config: RenderConfig, progress: @escaping (Double) -> Void) async throws {
        try? FileManager.default.removeItem(at: config.outputURL)

        guard let writer = try? AVAssetWriter(url: config.outputURL, fileType: .mov) else {
            throw RenderError.unableToCreateWriter
        }

        let outputSettings: [String: Any] = [
            AVVideoCodecKey: AVVideoCodecType.proRes4444,
            AVVideoWidthKey: config.width,
            AVVideoHeightKey: config.height
        ]

        let input = AVAssetWriterInput(mediaType: .video, outputSettings: outputSettings)
        input.expectsMediaDataInRealTime = false

        let pixelAttributes: [String: Any] = [
            kCVPixelBufferPixelFormatTypeKey as String: Int(kCVPixelFormatType_32BGRA),
            kCVPixelBufferWidthKey as String: config.width,
            kCVPixelBufferHeightKey as String: config.height
        ]

        let adaptor = AVAssetWriterInputPixelBufferAdaptor(assetWriterInput: input, sourcePixelBufferAttributes: pixelAttributes)

        guard writer.canAdd(input) else { throw RenderError.unableToCreateWriter }
        writer.add(input)

        guard writer.startWriting() else {
            throw RenderError.writeFailed(writer.error?.localizedDescription ?? "未知错误")
        }

        writer.startSession(atSourceTime: .zero)

        let style = config.targetInput.style
        let decimalsScale = max(1, Int(pow(10.0, Double(style.decimalPlaces))))
        let maxIntDigits = max(integerDigitsCount(value: config.startValue, decimalsScale: decimalsScale), integerDigitsCount(value: config.targetInput.value, decimalsScale: decimalsScale))

        let targetDigits = digitComponents(value: config.targetInput.value, decimalsScale: decimalsScale, integerDigits: maxIntDigits, decimalPlaces: style.decimalPlaces)
        let startDigits = digitComponents(value: config.startValue, decimalsScale: decimalsScale, integerDigits: maxIntDigits, decimalPlaces: style.decimalPlaces)

        let font = makeFont(family: config.fontFamily, weight: config.fontWeight, size: config.fontSize)
        let tokens = buildTokens(startDigits: startDigits, targetDigits: targetDigits, hasGrouping: style.hasGroupingSeparator, hasPercent: style.hasPercentSuffix, isNegative: style.isNegative || config.targetInput.value < 0)

        let totalFrames = max(1, Int((config.duration * Double(config.fps)).rounded()))

        for frame in 0..<totalFrames {
            while !input.isReadyForMoreMediaData {
                try await Task.sleep(nanoseconds: 1_000_000)
            }

            guard let pool = adaptor.pixelBufferPool else { throw RenderError.unableToCreatePixelBuffer }
            var maybeBuffer: CVPixelBuffer?
            CVPixelBufferPoolCreatePixelBuffer(kCFAllocatorDefault, pool, &maybeBuffer)
            guard let buffer = maybeBuffer else { throw RenderError.unableToCreatePixelBuffer }

            let p = totalFrames == 1 ? 1.0 : Double(frame) / Double(totalFrames - 1)
            renderFrame(pixelBuffer: buffer, width: config.width, height: config.height, tokens: tokens, progress: p, config: config, font: font)

            let ts = CMTime(value: Int64(frame), timescale: Int32(config.fps))
            if !adaptor.append(buffer, withPresentationTime: ts) {
                throw RenderError.writeFailed(writer.error?.localizedDescription ?? "写入帧失败")
            }

            progress(Double(frame + 1) / Double(totalFrames))
        }

        input.markAsFinished()
        try await withCheckedThrowingContinuation { (continuation: CheckedContinuation<Void, Error>) in
            writer.finishWriting {
                if writer.status == .completed {
                    continuation.resume(returning: ())
                } else {
                    continuation.resume(throwing: RenderError.writeFailed(writer.error?.localizedDescription ?? "未知写入错误"))
                }
            }
        }
    }

    private func renderFrame(
        pixelBuffer: CVPixelBuffer,
        width: Int,
        height: Int,
        tokens: [GlyphToken],
        progress: Double,
        config: RenderConfig,
        font: NSFont
    ) {
        CVPixelBufferLockBaseAddress(pixelBuffer, [])
        defer { CVPixelBufferUnlockBaseAddress(pixelBuffer, []) }

        guard let baseAddress = CVPixelBufferGetBaseAddress(pixelBuffer) else { return }

        guard let context = CGContext(
            data: baseAddress,
            width: width,
            height: height,
            bitsPerComponent: 8,
            bytesPerRow: CVPixelBufferGetBytesPerRow(pixelBuffer),
            space: CGColorSpaceCreateDeviceRGB(),
            bitmapInfo: CGImageAlphaInfo.premultipliedFirst.rawValue | CGBitmapInfo.byteOrder32Little.rawValue
        ) else { return }

        context.clear(CGRect(x: 0, y: 0, width: width, height: height))
        context.setAllowsAntialiasing(true)
        context.setShouldAntialias(true)

        let textColor = NSColor(red: CGFloat(config.textColor.x), green: CGFloat(config.textColor.y), blue: CGFloat(config.textColor.z), alpha: CGFloat(config.textColor.w))
        let attrs: [NSAttributedString.Key: Any] = [.font: font, .foregroundColor: textColor]

        if config.useStepJumpMode {
            let eased = config.easing.value(at: progress)
            let value = steppedValue(start: config.startValue, target: config.targetInput.value, progress: eased, steps: config.jumpSteps)
            let text = formatValue(value: value, style: config.targetInput.style)
            if config.hideZeroInStepJump && shouldHideZeroText(text) {
                return
            }
            drawStaticText(context: context, width: width, height: height, text: text, font: font, spacingMode: config.spacingMode, letterSpacing: CGFloat(config.letterSpacing), attrs: attrs)
            return
        }

        let monoDigitWidth = (0...9).map { ceil(("\($0)" as NSString).size(withAttributes: attrs).width) }.max() ?? ceil(("0" as NSString).size(withAttributes: attrs).width)
        let rollingCount = max(1, tokens.reduce(into: 0) { if case .rollingDigit = $1.kind { $0 += 1 } })
        let overallUp = config.targetInput.value >= config.startValue

        var statesByIndex: [Int: RollingState] = [:]
        var widths: [CGFloat] = []
        var totalWidth: CGFloat = 0

        for (index, token) in tokens.enumerated() {
            switch token.kind {
            case .staticChar(let ch):
                let w = ceil((String(ch) as NSString).size(withAttributes: attrs).width)
                widths.append(w)
                totalWidth += w
            case .rollingDigit(let startDigit, let targetDigit, let leftOrder, let digitIndex):
                let localProgress: Double
                if config.useCarryMode {
                    localProgress = config.easing.value(at: progress)
                } else {
                    let order = config.staggerOrder == .leftToRight ? leftOrder : (rollingCount - 1 - leftOrder)
                    localProgress = staggeredProgress(global: progress, order: order, rollingCount: rollingCount, spread: config.staggerSpread, span: config.digitSpan, easing: config.easing)
                }

                let state = rollingState(startDigit: startDigit, targetDigit: targetDigit, digitIndex: digitIndex, localProgress: localProgress, cycles: config.cyclesPerDigit, direction: config.direction, useCarryMode: config.useCarryMode, overallUp: overallUp)
                statesByIndex[index] = state

                let w: CGFloat
                switch config.spacingMode {
                case .monospacedDigits:
                    w = monoDigitWidth
                case .dynamic:
                    let p = ceil(("\(state.primaryDigit)" as NSString).size(withAttributes: attrs).width)
                    let s = ceil(("\(state.secondaryDigit)" as NSString).size(withAttributes: attrs).width)
                    w = max(p, s)
                }

                widths.append(w)
                totalWidth += w
            }
        }

        if tokens.count > 1 { totalWidth += CGFloat(tokens.count - 1) * CGFloat(config.letterSpacing) }

        let lineHeight = ceil(font.ascender - font.descender + font.leading)
        let baseY = floor((CGFloat(height) - lineHeight) * 0.5)
        var x = floor((CGFloat(width) - totalWidth) * 0.5)

        let nsGraphicsContext = NSGraphicsContext(cgContext: context, flipped: false)
        NSGraphicsContext.saveGraphicsState()
        NSGraphicsContext.current = nsGraphicsContext
        defer { NSGraphicsContext.restoreGraphicsState() }

        for (index, token) in tokens.enumerated() {
            let w = widths[index]
            switch token.kind {
            case .staticChar(let ch):
                (String(ch) as NSString).draw(at: CGPoint(x: x, y: baseY), withAttributes: attrs)
            case .rollingDigit:
                guard let state = statesByIndex[index] else { break }
                drawRollingDigit(context: context, attrs: attrs, state: state, x: x, y: baseY, slotWidth: w, slotHeight: lineHeight, edgeBlurWidth: CGFloat(config.edgeBlurWidth))
            }
            x += w + CGFloat(config.letterSpacing)
        }
    }

    private func drawStaticText(
        context: CGContext,
        width: Int,
        height: Int,
        text: String,
        font: NSFont,
        spacingMode: SpacingMode,
        letterSpacing: CGFloat,
        attrs: [NSAttributedString.Key: Any]
    ) {
        let chars = Array(text)
        let monoDigitWidth = (0...9).map { ceil(("\($0)" as NSString).size(withAttributes: attrs).width) }.max() ?? ceil(("0" as NSString).size(withAttributes: attrs).width)

        var widths: [CGFloat] = []
        var totalWidth: CGFloat = 0

        for ch in chars {
            let w: CGFloat
            if spacingMode == .monospacedDigits, ch.isNumber {
                w = monoDigitWidth
            } else {
                w = ceil((String(ch) as NSString).size(withAttributes: attrs).width)
            }
            widths.append(w)
            totalWidth += w
        }

        if chars.count > 1 { totalWidth += CGFloat(chars.count - 1) * letterSpacing }

        let lineHeight = ceil(font.ascender - font.descender + font.leading)
        let baseY = floor((CGFloat(height) - lineHeight) * 0.5)
        var x = floor((CGFloat(width) - totalWidth) * 0.5)

        let nsGraphicsContext = NSGraphicsContext(cgContext: context, flipped: false)
        NSGraphicsContext.saveGraphicsState()
        NSGraphicsContext.current = nsGraphicsContext
        defer { NSGraphicsContext.restoreGraphicsState() }

        for (idx, ch) in chars.enumerated() {
            (String(ch) as NSString).draw(at: CGPoint(x: x, y: baseY), withAttributes: attrs)
            x += widths[idx] + letterSpacing
        }
    }

    private func formatValue(value: Double, style: NumberStyleSpec) -> String {
        let formatter = NumberFormatter()
        formatter.numberStyle = .decimal
        formatter.usesGroupingSeparator = style.hasGroupingSeparator
        formatter.minimumFractionDigits = style.decimalPlaces
        formatter.maximumFractionDigits = style.decimalPlaces
        let core = formatter.string(from: NSNumber(value: value)) ?? String(format: "%.*f", style.decimalPlaces, value)
        return style.hasPercentSuffix ? core + "%" : core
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

    private func drawRollingDigit(
        context: CGContext,
        attrs: [NSAttributedString.Key: Any],
        state: RollingState,
        x: CGFloat,
        y: CGFloat,
        slotWidth: CGFloat,
        slotHeight: CGFloat,
        edgeBlurWidth: CGFloat
    ) {
        let y1: CGFloat
        let y2: CGFloat

        if state.movingUp {
            y1 = y - state.offset * slotHeight
            y2 = y + (1 - state.offset) * slotHeight
        } else {
            y1 = y + state.offset * slotHeight
            y2 = y - (1 - state.offset) * slotHeight
        }

        let slotRect = CGRect(x: x, y: y, width: slotWidth + 2, height: slotHeight)
        context.saveGState()
        context.clip(to: slotRect)
        context.beginTransparencyLayer(auxiliaryInfo: nil)
        ("\(state.primaryDigit)" as NSString).draw(at: CGPoint(x: x, y: y1), withAttributes: attrs)
        ("\(state.secondaryDigit)" as NSString).draw(at: CGPoint(x: x, y: y2), withAttributes: attrs)
        applyEdgeFadeMask(context: context, slotRect: slotRect, edgeBlurWidth: edgeBlurWidth)
        context.endTransparencyLayer()
        context.restoreGState()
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
        let clamped = min(1.0, max(0.0, localProgress))
        let value: Double
        let movingUp: Bool

        if useCarryMode {
            let extraCycles = max(0, digitIndex)
            if overallUp {
                let normalized = ((targetDigit - startDigit) % 10 + 10) % 10
                value = Double(startDigit) + clamped * Double(normalized + extraCycles * 10)
                movingUp = true
            } else {
                let normalized = ((startDigit - targetDigit) % 10 + 10) % 10
                value = Double(startDigit) - clamped * Double(normalized + extraCycles * 10)
                movingUp = false
            }
        } else {
            switch direction {
            case .up:
                let normalized = ((targetDigit - startDigit) % 10 + 10) % 10
                value = Double(startDigit) + clamped * Double(normalized + max(0, cycles) * 10)
                movingUp = true
            case .down:
                let normalized = ((startDigit - targetDigit) % 10 + 10) % 10
                value = Double(startDigit) - clamped * Double(normalized + max(0, cycles) * 10)
                movingUp = false
            }
        }

        let base = Int(floor(value))
        let frac = CGFloat(value - floor(value))
        if movingUp {
            return RollingState(primaryDigit: modulo10(base), secondaryDigit: modulo10(base + 1), offset: frac, movingUp: true)
        }
        return RollingState(primaryDigit: modulo10(base), secondaryDigit: modulo10(base - 1), offset: frac, movingUp: false)
    }

    private func buildTokens(
        startDigits: (integers: [Int], fractions: [Int]),
        targetDigits: (integers: [Int], fractions: [Int]),
        hasGrouping: Bool,
        hasPercent: Bool,
        isNegative: Bool
    ) -> [GlyphToken] {
        var tokens: [GlyphToken] = []
        if isNegative { tokens.append(.init(kind: .staticChar("-"))) }

        var rollingOrder = 0
        for idx in targetDigits.integers.indices {
            tokens.append(.init(kind: .rollingDigit(start: startDigits.integers[idx], target: targetDigits.integers[idx], order: rollingOrder, digitIndex: rollingOrder)))
            rollingOrder += 1
            let leftAfter = targetDigits.integers.count - idx - 1
            if hasGrouping, leftAfter > 0, leftAfter % 3 == 0 {
                tokens.append(.init(kind: .staticChar(",")))
            }
        }

        if !targetDigits.fractions.isEmpty {
            tokens.append(.init(kind: .staticChar(".")))
            for idx in targetDigits.fractions.indices {
                tokens.append(.init(kind: .rollingDigit(start: startDigits.fractions[idx], target: targetDigits.fractions[idx], order: rollingOrder, digitIndex: rollingOrder)))
                rollingOrder += 1
            }
        }

        if hasPercent { tokens.append(.init(kind: .staticChar("%"))) }
        return tokens
    }

    private func makeFont(family: String, weight: FontWeightOption, size: Double) -> NSFont {
        let descriptor = NSFontDescriptor(fontAttributes: [.family: family, .traits: [NSFontDescriptor.TraitKey.weight: weight.descriptorWeight]])
        if let custom = NSFont(descriptor: descriptor, size: size) { return custom }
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
        let safeGlobal = min(1.0, max(0.0, global))
        let orderRatio = rollingCount > 1 ? Double(order) / Double(rollingCount - 1) : 0
        let start = spread * orderRatio
        let local = (safeGlobal - start) / max(0.05, span)
        return easing.value(at: local)
    }

    private func applyEdgeFadeMask(context: CGContext, slotRect: CGRect, edgeBlurWidth: CGFloat) {
        let fadeHeight = min(max(0, edgeBlurWidth), slotRect.height * 0.49)
        guard fadeHeight > 0.5 else { return }
        let ratio = fadeHeight / max(1, slotRect.height)

        guard let gradient = CGGradient(
            colorSpace: CGColorSpaceCreateDeviceGray(),
            colorComponents: [1, 0, 1, 1, 1, 1, 1, 0],
            locations: [0, ratio, 1 - ratio, 1],
            count: 4
        ) else { return }

        context.saveGState()
        context.setBlendMode(.destinationIn)
        context.drawLinearGradient(gradient, start: CGPoint(x: slotRect.midX, y: slotRect.minY), end: CGPoint(x: slotRect.midX, y: slotRect.maxY), options: [])
        context.restoreGState()
    }

    private func integerDigitsCount(value: Double, decimalsScale: Int) -> Int {
        let scaled = Int((abs(value) * Double(decimalsScale)).rounded())
        let integerPart = scaled / max(1, decimalsScale)
        return max(1, String(integerPart).count)
    }

    private func digitComponents(value: Double, decimalsScale: Int, integerDigits: Int, decimalPlaces: Int) -> (integers: [Int], fractions: [Int]) {
        let scaled = Int((abs(value) * Double(decimalsScale)).rounded())
        let integerPart = scaled / max(1, decimalsScale)
        let fractionPart = scaled % max(1, decimalsScale)
        let integerChars = String(integerPart).compactMap { Int(String($0)) }
        let paddedIntegers = Array(repeating: 0, count: max(0, integerDigits - integerChars.count)) + integerChars
        let fractions = decimalPlaces > 0 ? String(format: "%0*d", decimalPlaces, fractionPart).compactMap { Int(String($0)) } : []
        return (paddedIntegers, fractions)
    }

    private func modulo10(_ v: Int) -> Int {
        let m = v % 10
        return m >= 0 ? m : m + 10
    }
}

private struct RollingState {
    let primaryDigit: Int
    let secondaryDigit: Int
    let offset: CGFloat
    let movingUp: Bool
}
