import UIKit

/// Receives the keys tapped on a `PinKeypadView`.
@MainActor
public protocol PinKeypadViewDelegate: AnyObject {
    func keypad(_ keypad: PinKeypadView, didTap key: PinKey)
}

/// The PIN keypad, built in UIKit (RF-06): 1 to 9, then biometrics, 0 and delete.
///
/// SwiftUI screens use it through `PinKeypad`. Every key is a VoiceOver "keyboard key" with its own
/// label; the keypad never keeps or reports what was typed, it only forwards each key.
public final class PinKeypadView: UIView {
    public weak var delegate: PinKeypadViewDelegate?

    /// SF Symbol of the bottom-left key (`faceid`, `touchid`). `nil` leaves the slot empty.
    public var biometricSymbol: String? {
        didSet { configureBiometricKey() }
    }

    /// What VoiceOver says for the bottom-left key, such as "Use Face ID".
    public var biometricLabel: String? {
        didSet { configureBiometricKey() }
    }

    static let keySize: CGFloat = 72
    private static let columnSpacing: CGFloat = 28
    private static let rowSpacing: CGFloat = 14

    private let biometricKey = PinKeypadView.makeKey(filled: false)

    override public init(frame: CGRect) {
        super.init(frame: frame)
        buildLayout()
        configureBiometricKey()
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { nil }

    // MARK: Layout

    private func buildLayout() {
        biometricKey.addAction(UIAction { [weak self] _ in self?.send(.biometrics) }, for: .touchUpInside)
        let rows: [[UIView]] = [
            [digitKey(1), digitKey(2), digitKey(3)],
            [digitKey(4), digitKey(5), digitKey(6)],
            [digitKey(7), digitKey(8), digitKey(9)],
            [biometricKey, digitKey(0), deleteKey()],
        ]
        let column = UIStackView(
            arrangedSubviews: rows.map { keys in
                let row = UIStackView(arrangedSubviews: keys)
                row.axis = .horizontal
                row.spacing = Self.columnSpacing
                return row
            }
        )
        column.axis = .vertical
        column.spacing = Self.rowSpacing
        column.alignment = .center
        column.translatesAutoresizingMaskIntoConstraints = false
        addSubview(column)
        NSLayoutConstraint.activate([
            column.topAnchor.constraint(equalTo: topAnchor),
            column.bottomAnchor.constraint(equalTo: bottomAnchor),
            column.centerXAnchor.constraint(equalTo: centerXAnchor),
            column.leadingAnchor.constraint(greaterThanOrEqualTo: leadingAnchor),
            column.trailingAnchor.constraint(lessThanOrEqualTo: trailingAnchor),
        ])
    }

    private func digitKey(_ digit: Int) -> UIButton {
        let key = Self.makeKey(filled: true)
        key.configuration?.attributedTitle = AttributedString(
            "\(digit)",
            attributes: AttributeContainer([.font: Self.digitFont])
        )
        key.accessibilityLabel = "\(digit)"
        key.addAction(UIAction { [weak self] _ in self?.send(.digit(digit)) }, for: .touchUpInside)
        return key
    }

    private func deleteKey() -> UIButton {
        let key = Self.makeKey(filled: false)
        key.configuration?.image = UIImage(systemName: "delete.left", withConfiguration: Self.symbolConfiguration)
        key.accessibilityLabel = String(localized: "pin.delete", bundle: .module)
        key.addAction(UIAction { [weak self] _ in self?.send(.delete) }, for: .touchUpInside)
        return key
    }

    private func configureBiometricKey() {
        let symbol = biometricSymbol.flatMap { UIImage(systemName: $0, withConfiguration: Self.symbolConfiguration) }
        biometricKey.configuration?.image = symbol
        // Hidden with alpha, not `isHidden`, so the stack keeps the empty slot and 0 stays centred.
        biometricKey.alpha = symbol == nil ? 0 : 1
        biometricKey.isUserInteractionEnabled = symbol != nil
        biometricKey.isAccessibilityElement = symbol != nil
        biometricKey.accessibilityLabel = biometricLabel
    }

    private func send(_ key: PinKey) {
        delegate?.keypad(self, didTap: key)
    }

    // MARK: Styling

    private static func makeKey(filled: Bool) -> UIButton {
        var configuration: UIButton.Configuration = filled ? .filled() : .plain()
        configuration.cornerStyle = .capsule
        configuration.baseBackgroundColor = ColorToken.soft.uiColor
        configuration.baseForegroundColor = ColorToken.ink.uiColor
        let key = UIButton(configuration: configuration)
        key.accessibilityTraits.insert(.keyboardKey)
        key.translatesAutoresizingMaskIntoConstraints = false
        NSLayoutConstraint.activate([
            key.widthAnchor.constraint(equalToConstant: keySize),
            key.heightAnchor.constraint(equalToConstant: keySize),
        ])
        return key
    }

    /// Unbounded, growing with Dynamic Type but capped so it always fits the fixed key.
    private static var digitFont: UIFont {
        let base = UIFont(name: FontFile.unboundedMedium.rawValue, size: 24) ?? .systemFont(ofSize: 24, weight: .medium)
        return UIFontMetrics(forTextStyle: .title2).scaledFont(for: base, maximumPointSize: 30)
    }

    private static let symbolConfiguration = UIImage.SymbolConfiguration(pointSize: 24, weight: .regular)
}
