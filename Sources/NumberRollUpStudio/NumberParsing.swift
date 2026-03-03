import Foundation

enum NumberInputParser {
    static func parse(input: String) throws -> ParsedNumberInput {
        let trimmed = input.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else {
            throw ParserError.emptyInput
        }

        let hasPercent = trimmed.contains("%")
        let isNegative = trimmed.contains("-")

        let normalized = trimmed
            .replacingOccurrences(of: "%", with: "")
            .replacingOccurrences(of: ",", with: "")
            .replacingOccurrences(of: " ", with: "")

        guard let numericValue = Double(normalized) else {
            throw ParserError.invalidNumber
        }

        let decimalPlaces: Int
        if let dotIndex = trimmed.firstIndex(of: ".") {
            let afterDot = trimmed[trimmed.index(after: dotIndex)...]
            let cleanAfterDot = afterDot
                .replacingOccurrences(of: "%", with: "")
                .replacingOccurrences(of: ",", with: "")
                .replacingOccurrences(of: " ", with: "")
            decimalPlaces = cleanAfterDot.count
        } else {
            decimalPlaces = 0
        }

        let style = NumberStyleSpec(
            decimalPlaces: decimalPlaces,
            hasGroupingSeparator: trimmed.contains(","),
            hasPercentSuffix: hasPercent,
            isNegative: isNegative
        )

        return ParsedNumberInput(
            original: trimmed,
            value: numericValue,
            style: style
        )
    }

    enum ParserError: LocalizedError {
        case emptyInput
        case invalidNumber

        var errorDescription: String? {
            switch self {
            case .emptyInput:
                return "请输入目标数字。"
            case .invalidNumber:
                return "无法解析数字，请检查格式（例如 12,345.67%）。"
            }
        }
    }
}
