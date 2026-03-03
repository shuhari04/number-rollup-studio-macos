import Foundation

enum RollDirection: String, CaseIterable, Identifiable {
    case up
    case down

    var id: String { rawValue }

    var displayName: String {
        switch self {
        case .up: return "Up"
        case .down: return "Down"
        }
    }
}

enum EasingStyle: String, CaseIterable, Identifiable {
    case linear
    case easeInCubic
    case easeOutCubic
    case easeInOutCubic

    var id: String { rawValue }

    var displayName: String {
        switch self {
        case .linear: return "Linear"
        case .easeInCubic: return "Ease In"
        case .easeOutCubic: return "Ease Out"
        case .easeInOutCubic: return "Ease In-Out"
        }
    }

    func value(at t: Double) -> Double {
        let clamped = min(1.0, max(0.0, t))
        switch self {
        case .linear:
            return clamped
        case .easeInCubic:
            return clamped * clamped * clamped
        case .easeOutCubic:
            return 1.0 - pow(1.0 - clamped, 3)
        case .easeInOutCubic:
            if clamped < 0.5 {
                return 4 * clamped * clamped * clamped
            }
            return 1.0 - pow(-2.0 * clamped + 2.0, 3) / 2.0
        }
    }
}

enum StaggerOrder: String, CaseIterable, Identifiable {
    case leftToRight
    case rightToLeft

    var id: String { rawValue }

    var displayName: String {
        switch self {
        case .leftToRight: return "Left -> Right"
        case .rightToLeft: return "Right -> Left"
        }
    }
}

enum FontWeightOption: String, CaseIterable, Identifiable {
    case thin
    case light
    case regular
    case medium
    case semibold
    case bold
    case black

    var id: String { rawValue }

    var displayName: String {
        switch self {
        case .thin: return "Thin"
        case .light: return "Light"
        case .regular: return "Regular"
        case .medium: return "Medium"
        case .semibold: return "Semibold"
        case .bold: return "Bold"
        case .black: return "Black"
        }
    }

    var descriptorWeight: CGFloat {
        switch self {
        case .thin: return -0.8
        case .light: return -0.4
        case .regular: return 0.0
        case .medium: return 0.23
        case .semibold: return 0.3
        case .bold: return 0.4
        case .black: return 0.62
        }
    }
}

enum SpacingMode: String, CaseIterable, Identifiable {
    case monospacedDigits
    case dynamic

    var id: String { rawValue }

    var displayName: String {
        switch self {
        case .monospacedDigits: return "Monospaced Digits"
        case .dynamic: return "Dynamic"
        }
    }
}

struct NumberStyleSpec {
    let decimalPlaces: Int
    let hasGroupingSeparator: Bool
    let hasPercentSuffix: Bool
    let isNegative: Bool
}

struct ParsedNumberInput {
    let original: String
    let value: Double
    let style: NumberStyleSpec
}

struct RenderConfig {
    var targetInput: ParsedNumberInput
    var startValue: Double
    var width: Int
    var height: Int
    var fps: Int
    var duration: Double
    var fontFamily: String
    var fontWeight: FontWeightOption
    var fontSize: Double
    var spacingMode: SpacingMode
    var letterSpacing: Double
    var cyclesPerDigit: Int
    var direction: RollDirection
    var easing: EasingStyle
    var staggerSpread: Double
    var digitSpan: Double
    var staggerOrder: StaggerOrder
    var useCarryMode: Bool
    var useStepJumpMode: Bool
    var jumpSteps: Int
    var hideZeroInStepJump: Bool
    var edgeBlurWidth: Double
    var textColor: SIMD4<Double>
    var outputURL: URL
}
