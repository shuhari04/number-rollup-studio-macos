import AppKit
import SwiftUI

struct ContentView: View {
    @State private var targetInput = "12,345.67%"
    @State private var startInput = "0"

    @State private var width = "1920"
    @State private var height = "1080"
    @State private var autoSize = true
    @State private var autoWidthPadding = "140"
    @State private var autoHeightPadding = "90"

    @State private var fps = "60"
    @State private var duration = "2.5"

    @State private var fontSize = "220"
    @State private var selectedFontFamily = "Playfair Display"
    @State private var fontWeight: FontWeightOption = .regular
    @State private var spacingMode: SpacingMode = .dynamic
    @State private var letterSpacing = "0"

    @State private var cyclesPerDigit = "1"
    @State private var staggerSpread = "0.24"
    @State private var digitSpan = "0.76"
    @State private var edgeBlurWidth = "24"

    @State private var direction: RollDirection = .up
    @State private var easing: EasingStyle = .easeOutCubic
    @State private var staggerOrder: StaggerOrder = .rightToLeft
    @State private var useCarryMode = false
    @State private var useStepJumpMode = false
    @State private var jumpSteps = "12"
    @State private var hideZeroInStepJump = true

    @State private var textColor: Color = .white

    @State private var isExporting = false
    @State private var exportProgress: Double = 0
    @State private var statusMessage = "Ready"
    @State private var errorMessage: String?
    @State private var batchTargetsText = "1,200\\n2,500\\n3,800"

    private let availableFonts = NSFontManager.shared.availableFontFamilies.sorted()

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text("Number Roll Up Video Studio")
                .font(.title2.weight(.semibold))

            GroupBox("Input") {
                VStack(alignment: .leading, spacing: 10) {
                    LabeledField(title: "Target Number", text: $targetInput)
                    LabeledField(title: "Start Number", text: $startInput)
                    Text("支持格式示例：12,345 / 12,345.67 / 98.5%")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                .padding(.top, 6)
            }

            GroupBox("Video") {
                VStack(alignment: .leading, spacing: 10) {
                    HStack(spacing: 16) {
                        Toggle("Auto Size", isOn: $autoSize)
                        LabeledField(title: "FPS", text: $fps)
                            .frame(maxWidth: 140)
                        LabeledField(title: "Duration(s)", text: $duration)
                            .frame(maxWidth: 140)
                    }

                    if autoSize {
                        HStack(spacing: 12) {
                            LabeledField(title: "Width Padding", text: $autoWidthPadding)
                                .frame(maxWidth: 160)
                            LabeledField(title: "Height Padding", text: $autoHeightPadding)
                                .frame(maxWidth: 160)
                            Text("Estimated: \(resolvedPreviewSize.width)x\(resolvedPreviewSize.height)")
                                .font(.callout)
                                .foregroundStyle(.secondary)
                        }
                    } else {
                        HStack(spacing: 12) {
                            LabeledField(title: "Width", text: $width)
                            LabeledField(title: "Height", text: $height)
                        }
                    }
                }
                .padding(.top, 6)
            }

            GroupBox("Style & Motion") {
                VStack(alignment: .leading, spacing: 10) {
                    HStack {
                        VStack(alignment: .leading, spacing: 6) {
                            Text("Font")
                            Picker("Font", selection: $selectedFontFamily) {
                                ForEach(availableFonts, id: \.self) { family in
                                    Text(family).tag(family)
                                }
                            }
                            .labelsHidden()
                        }

                        VStack(alignment: .leading, spacing: 6) {
                            Text("Weight")
                            Picker("Weight", selection: $fontWeight) {
                                ForEach(FontWeightOption.allCases) { option in
                                    Text(option.displayName).tag(option)
                                }
                            }
                            .frame(maxWidth: 160)
                        }

                        LabeledField(title: "Font Size", text: $fontSize)
                            .frame(maxWidth: 130)

                        VStack(alignment: .leading, spacing: 6) {
                            Text("Spacing Mode")
                            Picker("Spacing Mode", selection: $spacingMode) {
                                ForEach(SpacingMode.allCases) { mode in
                                    Text(mode.displayName).tag(mode)
                                }
                            }
                            .frame(maxWidth: 170)
                        }

                        LabeledField(title: "Letter Spacing", text: $letterSpacing)
                            .frame(maxWidth: 130)

                        VStack(alignment: .leading, spacing: 6) {
                            Text("Direction")
                            Picker("Direction", selection: $direction) {
                                ForEach(RollDirection.allCases) { item in
                                    Text(item.displayName).tag(item)
                                }
                            }
                            .pickerStyle(.segmented)
                        }
                    }

                    HStack {
                        Toggle("Step Jump", isOn: $useStepJumpMode)
                            .help("按 n 次离散跳变递增，不滚动")

                        LabeledField(title: "Jump Count", text: $jumpSteps)
                            .frame(maxWidth: 120)
                            .disabled(!useStepJumpMode)

                        Toggle("Hide Zero", isOn: $hideZeroInStepJump)
                            .help("Step Jump 中全零文本显示为空白")
                            .disabled(!useStepJumpMode)

                        Toggle("Monotonic Carry", isOn: $useCarryMode)
                            .help("高位慢，低位快；按整体数值单调变化")
                            .disabled(useStepJumpMode)

                        LabeledField(title: "Cycles", text: $cyclesPerDigit)
                            .frame(maxWidth: 120)
                            .disabled(useCarryMode || useStepJumpMode)

                        LabeledField(title: "Stagger Spread", text: $staggerSpread)
                            .frame(maxWidth: 140)
                            .disabled(useCarryMode || useStepJumpMode)

                        LabeledField(title: "Digit Span", text: $digitSpan)
                            .frame(maxWidth: 120)
                            .disabled(useCarryMode || useStepJumpMode)

                        LabeledField(title: "Edge Blur Width", text: $edgeBlurWidth)
                            .frame(maxWidth: 150)
                    }

                    HStack {
                        VStack(alignment: .leading, spacing: 6) {
                            Text("Easing")
                            Picker("Easing", selection: $easing) {
                                ForEach(EasingStyle.allCases) { item in
                                    Text(item.displayName).tag(item)
                                }
                            }
                            .frame(width: 220)
                        }

                        VStack(alignment: .leading, spacing: 6) {
                            Text("Stagger Order")
                            Picker("Stagger Order", selection: $staggerOrder) {
                                ForEach(StaggerOrder.allCases) { item in
                                    Text(item.displayName).tag(item)
                                }
                            }
                            .disabled(useCarryMode || useStepJumpMode)
                        }

                        VStack(alignment: .leading, spacing: 6) {
                            Text("Text Color")
                            ColorPicker("", selection: $textColor, supportsOpacity: true)
                                .labelsHidden()
                        }
                    }
                }
                .padding(.top, 6)
            }

            GroupBox("Preview") {
                RollPreviewView(
                    targetInput: targetInput,
                    startInput: startInput,
                    durationText: duration,
                    fontFamily: selectedFontFamily,
                    fontWeight: fontWeight,
                    fontSizeText: fontSize,
                    spacingMode: spacingMode,
                    letterSpacingText: letterSpacing,
                    cyclesText: cyclesPerDigit,
                    direction: direction,
                    easing: easing,
                    staggerSpreadText: staggerSpread,
                    digitSpanText: digitSpan,
                    staggerOrder: staggerOrder,
                    useCarryMode: useCarryMode,
                    useStepJumpMode: useStepJumpMode,
                    jumpStepsText: jumpSteps,
                    hideZeroInStepJump: hideZeroInStepJump,
                    edgeBlurWidthText: edgeBlurWidth,
                    textColor: textColor,
                    videoWidth: resolvedPreviewSize.width,
                    videoHeight: resolvedPreviewSize.height
                )
                .padding(.top, 6)
            }

            GroupBox("Batch Export") {
                VStack(alignment: .leading, spacing: 8) {
                    Text("每行一个目标数字，也支持逗号分隔。")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                    TextEditor(text: $batchTargetsText)
                        .font(.system(.body, design: .monospaced))
                        .frame(minHeight: 84, maxHeight: 140)
                        .overlay(
                            RoundedRectangle(cornerRadius: 6)
                                .stroke(Color.secondary.opacity(0.2), lineWidth: 1)
                        )

                    HStack {
                        Button("Batch Export To Folder") {
                            exportBatchVideos()
                        }
                        .disabled(isExporting)
                        Text("输出文件名将使用目标数字。")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                }
                .padding(.top, 6)
            }

            HStack(spacing: 12) {
                Button(action: exportVideo) {
                    Text(isExporting ? "Exporting..." : "Export Transparent .mov")
                }
                .disabled(isExporting)

                ProgressView(value: exportProgress)
                    .frame(width: 220)

                Text(statusMessage)
                    .font(.callout)
                    .foregroundColor(errorMessage == nil ? .secondary : .red)
            }

            Spacer(minLength: 0)
        }
        .padding(20)
    }

    private var resolvedPreviewSize: (width: Int, height: Int) {
        guard autoSize,
              let parsedTarget = try? NumberInputParser.parse(input: targetInput),
              let startValue = try? parseStartValue(startInput),
              let fontSizeValue = Double(fontSize), fontSizeValue > 0,
              let letterSpacingValue = Double(letterSpacing),
              let padW = Double(autoWidthPadding), padW >= 0,
              let padH = Double(autoHeightPadding), padH >= 0 else {
            let manualW = Int(width) ?? 1920
            let manualH = Int(height) ?? 1080
            return (max(64, manualW), max(64, manualH))
        }

        let font = makeFont(family: selectedFontFamily, weight: fontWeight, size: fontSizeValue)
        return estimateAutoSize(
            target: parsedTarget,
            startValue: startValue,
            font: font,
            spacingMode: spacingMode,
            letterSpacing: CGFloat(letterSpacingValue),
            horizontalPadding: CGFloat(padW),
            verticalPadding: CGFloat(padH)
        )
    }

    private func exportVideo() {
        errorMessage = nil

        guard let fpsValue = Int(fps), fpsValue > 0,
              let durationValue = Double(duration), durationValue > 0,
              let fontSizeValue = Double(fontSize), fontSizeValue > 0,
              let letterSpacingValue = Double(letterSpacing),
              let cyclesValue = Int(cyclesPerDigit), cyclesValue >= 0,
              let jumpStepsValue = Int(jumpSteps), jumpStepsValue > 0,
              let staggerSpreadValue = Double(staggerSpread), staggerSpreadValue >= 0, staggerSpreadValue <= 1,
              let digitSpanValue = Double(digitSpan), digitSpanValue > 0, digitSpanValue <= 1.5,
              let edgeBlurValue = Double(edgeBlurWidth), edgeBlurValue >= 0 else {
            setError("请检查参数：FPS/时长/字号/字间距/Cycles/Spread/Span/Jump Count/Edge Blur Width。")
            return
        }

        let parsedTarget: ParsedNumberInput
        do {
            parsedTarget = try NumberInputParser.parse(input: targetInput)
        } catch {
            setError(error.localizedDescription)
            return
        }

        let startValue: Double
        do {
            startValue = try parseStartValue(startInput)
        } catch {
            setError(error.localizedDescription)
            return
        }

        let resolvedSize: (Int, Int)
        if autoSize {
            guard let padW = Double(autoWidthPadding), padW >= 0,
                  let padH = Double(autoHeightPadding), padH >= 0 else {
                setError("Auto Size 的 padding 需要为非负数。")
                return
            }
            let font = makeFont(family: selectedFontFamily, weight: fontWeight, size: fontSizeValue)
            let estimated = estimateAutoSize(
                target: parsedTarget,
                startValue: startValue,
                font: font,
                spacingMode: spacingMode,
                letterSpacing: CGFloat(letterSpacingValue),
                horizontalPadding: CGFloat(padW),
                verticalPadding: CGFloat(padH)
            )
            resolvedSize = (estimated.width, estimated.height)
        } else {
            guard let widthValue = Int(width), widthValue > 0,
                  let heightValue = Int(height), heightValue > 0 else {
                setError("请检查手动分辨率 width / height。")
                return
            }
            resolvedSize = (widthValue, heightValue)
        }

        let panel = NSSavePanel()
        panel.allowedContentTypes = [.movie]
        panel.canCreateDirectories = true
        panel.nameFieldStringValue = "rollup-transparent.mov"
        panel.title = "导出透明背景视频"

        guard panel.runModal() == .OK, let outputURL = panel.url else {
            statusMessage = "已取消导出"
            return
        }

        let rgba = textColor.rgbaSIMD

        isExporting = true
        exportProgress = 0
        statusMessage = "正在导出..."

        let config = RenderConfig(
            targetInput: parsedTarget,
            startValue: startValue,
            width: resolvedSize.0,
            height: resolvedSize.1,
            fps: fpsValue,
            duration: durationValue,
            fontFamily: selectedFontFamily,
            fontWeight: fontWeight,
            fontSize: fontSizeValue,
            spacingMode: spacingMode,
            letterSpacing: letterSpacingValue,
            cyclesPerDigit: cyclesValue,
            direction: direction,
            easing: easing,
            staggerSpread: staggerSpreadValue,
            digitSpan: digitSpanValue,
            staggerOrder: staggerOrder,
            useCarryMode: useCarryMode,
            useStepJumpMode: useStepJumpMode,
            jumpSteps: jumpStepsValue,
            hideZeroInStepJump: hideZeroInStepJump,
            edgeBlurWidth: edgeBlurValue,
            textColor: rgba,
            outputURL: outputURL
        )

        Task.detached(priority: .userInitiated) {
            let renderer = RollVideoRenderer()
            do {
                try await renderer.render(config: config) { p in
                    Task { @MainActor in
                        exportProgress = p
                    }
                }

                await MainActor.run {
                    isExporting = false
                    statusMessage = "导出完成：\(outputURL.lastPathComponent)"
                }
            } catch {
                await MainActor.run {
                    isExporting = false
                    setError(error.localizedDescription)
                }
            }
        }
    }

    private func exportBatchVideos() {
        errorMessage = nil

        let targets = parseBatchTargets(batchTargetsText)
        guard !targets.isEmpty else {
            setError("请先输入至少一个目标数字。")
            return
        }

        guard let fpsValue = Int(fps), fpsValue > 0,
              let durationValue = Double(duration), durationValue > 0,
              let fontSizeValue = Double(fontSize), fontSizeValue > 0,
              let letterSpacingValue = Double(letterSpacing),
              let cyclesValue = Int(cyclesPerDigit), cyclesValue >= 0,
              let jumpStepsValue = Int(jumpSteps), jumpStepsValue > 0,
              let staggerSpreadValue = Double(staggerSpread), staggerSpreadValue >= 0, staggerSpreadValue <= 1,
              let digitSpanValue = Double(digitSpan), digitSpanValue > 0, digitSpanValue <= 1.5,
              let edgeBlurValue = Double(edgeBlurWidth), edgeBlurValue >= 0 else {
            setError("请检查参数：FPS/时长/字号/字间距/Cycles/Spread/Span/Jump Count/Edge Blur Width。")
            return
        }

        let startValue: Double
        do {
            startValue = try parseStartValue(startInput)
        } catch {
            setError(error.localizedDescription)
            return
        }

        let baseSize: (Int, Int)
        if autoSize {
            guard let padW = Double(autoWidthPadding), padW >= 0,
                  let padH = Double(autoHeightPadding), padH >= 0 else {
                setError("Auto Size 的 padding 需要为非负数。")
                return
            }
            // Base size uses current target input, each target below will be recalculated.
            if let parsedCurrent = try? NumberInputParser.parse(input: targetInput) {
                let font = makeFont(family: selectedFontFamily, weight: fontWeight, size: fontSizeValue)
                let estimated = estimateAutoSize(
                    target: parsedCurrent,
                    startValue: startValue,
                    font: font,
                    spacingMode: spacingMode,
                    letterSpacing: CGFloat(letterSpacingValue),
                    horizontalPadding: CGFloat(padW),
                    verticalPadding: CGFloat(padH)
                )
                baseSize = (estimated.width, estimated.height)
            } else {
                baseSize = resolvedPreviewSize
            }
        } else {
            guard let widthValue = Int(width), widthValue > 0,
                  let heightValue = Int(height), heightValue > 0 else {
                setError("请检查手动分辨率 width / height。")
                return
            }
            baseSize = (widthValue, heightValue)
        }

        let panel = NSOpenPanel()
        panel.canChooseDirectories = true
        panel.canChooseFiles = false
        panel.canCreateDirectories = true
        panel.allowsMultipleSelection = false
        panel.prompt = "选择输出目录"

        guard panel.runModal() == .OK, let outputFolder = panel.url else {
            statusMessage = "已取消批量导出"
            return
        }

        var usedNames: Set<String> = []
        var jobs: [(name: String, config: RenderConfig)] = []

        do {
            for rawTarget in targets {
                let parsedTarget = try NumberInputParser.parse(input: rawTarget)

                let renderSize: (Int, Int)
                if autoSize, let padW = Double(autoWidthPadding), let padH = Double(autoHeightPadding) {
                    let font = makeFont(family: selectedFontFamily, weight: fontWeight, size: fontSizeValue)
                    let estimated = estimateAutoSize(
                        target: parsedTarget,
                        startValue: startValue,
                        font: font,
                        spacingMode: spacingMode,
                        letterSpacing: CGFloat(letterSpacingValue),
                        horizontalPadding: CGFloat(padW),
                        verticalPadding: CGFloat(padH)
                    )
                    renderSize = (estimated.width, estimated.height)
                } else {
                    renderSize = baseSize
                }

                let baseName = sanitizedFileName(from: parsedTarget.original)
                let uniqueName = makeUniqueFileName(base: baseName, used: &usedNames)
                let outputURL = outputFolder.appendingPathComponent("\(uniqueName).mov")

                let config = RenderConfig(
                    targetInput: parsedTarget,
                    startValue: startValue,
                    width: renderSize.0,
                    height: renderSize.1,
                    fps: fpsValue,
                    duration: durationValue,
                    fontFamily: selectedFontFamily,
                    fontWeight: fontWeight,
                    fontSize: fontSizeValue,
                    spacingMode: spacingMode,
                    letterSpacing: letterSpacingValue,
                    cyclesPerDigit: cyclesValue,
                    direction: direction,
                    easing: easing,
                    staggerSpread: staggerSpreadValue,
                    digitSpan: digitSpanValue,
                    staggerOrder: staggerOrder,
                    useCarryMode: useCarryMode,
                    useStepJumpMode: useStepJumpMode,
                    jumpSteps: jumpStepsValue,
                    hideZeroInStepJump: hideZeroInStepJump,
                    edgeBlurWidth: edgeBlurValue,
                    textColor: textColor.rgbaSIMD,
                    outputURL: outputURL
                )
                jobs.append((name: uniqueName, config: config))
            }
        } catch {
            setError("批量目标解析失败：\(error.localizedDescription)")
            return
        }

        isExporting = true
        exportProgress = 0
        statusMessage = "批量导出中..."

        Task.detached(priority: .userInitiated) {
            let renderer = RollVideoRenderer()

            do {
                for (idx, job) in jobs.enumerated() {
                    try await renderer.render(config: job.config) { local in
                        let overall = (Double(idx) + local) / Double(max(1, jobs.count))
                        Task { @MainActor in
                            exportProgress = overall
                            statusMessage = "批量导出中 (\(idx + 1)/\(jobs.count)): \(job.name)"
                        }
                    }
                }

                await MainActor.run {
                    isExporting = false
                    statusMessage = "批量导出完成，共 \(jobs.count) 个视频"
                    exportProgress = 1
                }
            } catch {
                await MainActor.run {
                    isExporting = false
                    setError("批量导出失败：\(error.localizedDescription)")
                }
            }
        }
    }

    private func parseBatchTargets(_ text: String) -> [String] {
        text
            .split(whereSeparator: { $0 == "\n" || $0 == "," || $0 == "，" || $0 == ";" || $0 == "；" })
            .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
            .filter { !$0.isEmpty }
    }

    private func sanitizedFileName(from raw: String) -> String {
        let invalid = CharacterSet(charactersIn: "/:\\?%*|\"<>")
        let cleaned = raw.unicodeScalars.map { invalid.contains($0) ? "_" : Character($0) }
        let result = String(cleaned).trimmingCharacters(in: .whitespacesAndNewlines)
        return result.isEmpty ? "output" : result
    }

    private func makeUniqueFileName(base: String, used: inout Set<String>) -> String {
        if !used.contains(base) {
            used.insert(base)
            return base
        }
        var index = 2
        while used.contains("\(base)-\(index)") {
            index += 1
        }
        let unique = "\(base)-\(index)"
        used.insert(unique)
        return unique
    }

    private func parseStartValue(_ text: String) throws -> Double {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        if trimmed.isEmpty {
            return 0
        }
        let normalized = trimmed
            .replacingOccurrences(of: ",", with: "")
            .replacingOccurrences(of: "%", with: "")
            .replacingOccurrences(of: " ", with: "")
        guard let value = Double(normalized) else {
            throw StartParseError.invalid
        }
        return value
    }

    private func setError(_ message: String) {
        errorMessage = message
        statusMessage = message
    }

    private func makeFont(family: String, weight: FontWeightOption, size: Double) -> NSFont {
        let descriptor = NSFontDescriptor(fontAttributes: [
            .family: family,
            .traits: [NSFontDescriptor.TraitKey.weight: weight.descriptorWeight]
        ])
        if let custom = NSFont(descriptor: descriptor, size: size) {
            return custom
        }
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

    private func estimateAutoSize(
        target: ParsedNumberInput,
        startValue: Double,
        font: NSFont,
        spacingMode: SpacingMode,
        letterSpacing: CGFloat,
        horizontalPadding: CGFloat,
        verticalPadding: CGFloat
    ) -> (width: Int, height: Int) {
        let style = target.style
        let decimalsScale = max(1, Int(pow(10.0, Double(style.decimalPlaces))))

        let maxIntDigits = max(
            integerDigitsCount(value: startValue, decimalsScale: decimalsScale),
            integerDigitsCount(value: target.value, decimalsScale: decimalsScale)
        )

        let attrs: [NSAttributedString.Key: Any] = [.font: font]
        let dynamicDigitWidth = ceil(("0" as NSString).size(withAttributes: attrs).width)
        let monoDigitWidth = (0...9).map { ceil(("\($0)" as NSString).size(withAttributes: attrs).width) }.max() ?? dynamicDigitWidth
        let digitWidth = spacingMode == .monospacedDigits ? monoDigitWidth : dynamicDigitWidth

        let commaWidth = ceil(("," as NSString).size(withAttributes: attrs).width)
        let dotWidth = ceil(("." as NSString).size(withAttributes: attrs).width)
        let percentWidth = ceil(("%" as NSString).size(withAttributes: attrs).width)
        let minusWidth = ceil(("-" as NSString).size(withAttributes: attrs).width)

        let commaCount = style.hasGroupingSeparator ? max(0, (maxIntDigits - 1) / 3) : 0

        var totalWidth: CGFloat = 0
        totalWidth += CGFloat(maxIntDigits) * digitWidth
        totalWidth += CGFloat(commaCount) * commaWidth

        if style.decimalPlaces > 0 {
            totalWidth += dotWidth
            totalWidth += CGFloat(style.decimalPlaces) * digitWidth
        }

        if style.hasPercentSuffix {
            totalWidth += percentWidth
        }

        if style.isNegative || target.value < 0 {
            totalWidth += minusWidth
        }

        let symbolCount = maxIntDigits + commaCount + (style.decimalPlaces > 0 ? (1 + style.decimalPlaces) : 0) + (style.hasPercentSuffix ? 1 : 0) + ((style.isNegative || target.value < 0) ? 1 : 0)
        if symbolCount > 1 {
            totalWidth += CGFloat(symbolCount - 1) * letterSpacing
        }

        let lineHeight = ceil(font.ascender - font.descender + font.leading)
        let estWidth = Int(ceil(totalWidth + 2 * horizontalPadding))
        let estHeight = Int(ceil(lineHeight + 2 * verticalPadding))
        return (max(64, estWidth), max(64, estHeight))
    }

    private func integerDigitsCount(value: Double, decimalsScale: Int) -> Int {
        let scaled = Int((abs(value) * Double(decimalsScale)).rounded())
        let integerPart = scaled / max(1, decimalsScale)
        return max(1, String(integerPart).count)
    }

    private enum StartParseError: LocalizedError {
        case invalid
        var errorDescription: String? { "Start Number 解析失败。" }
    }
}

private struct LabeledField: View {
    let title: String
    @Binding var text: String

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(title)
            TextField("", text: $text)
                .textFieldStyle(.roundedBorder)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

private extension Color {
    var rgbaSIMD: SIMD4<Double> {
        let ns = NSColor(self).usingColorSpace(.deviceRGB) ?? .white
        return SIMD4<Double>(
            Double(ns.redComponent),
            Double(ns.greenComponent),
            Double(ns.blueComponent),
            Double(ns.alphaComponent)
        )
    }
}
