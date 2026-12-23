import Core
import DesignSystem
import UIKit

/// One row, as the mockup: the pin icon, the name with the distance, and below them the address with
/// the state. With the accessibility text sizes everything stacks, so nothing is cut.
final class ATMCell: UITableViewCell {
    static let reuseIdentifier = "ATMCell"

    let nameLabel = UILabel.token(.text(17, weight: .semibold), color: .ink)
    let addressLabel = UILabel.token(.text(13, relativeTo: .subheadline), color: .muted)
    let distanceLabel = UILabel.token(.text(15, weight: .bold, relativeTo: .subheadline), color: .ink)
    let stateBadge = BadgeLabel()

    private let topLine = UIStackView()
    private let bottomLine = UIStackView()

    override init(style: UITableViewCell.CellStyle, reuseIdentifier: String?) {
        super.init(style: style, reuseIdentifier: reuseIdentifier)
        backgroundColor = ColorToken.surface.uiColor
        buildLayout()
        arrangeForTextSize()
        registerForTraitChanges([UITraitPreferredContentSizeCategory.self]) { (cell: ATMCell, _) in
            cell.arrangeForTextSize()
        }
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { nil }

    func show(_ atm: ATM, locale: Locale) {
        nameLabel.text = atm.name
        addressLabel.text = atm.address
        distanceLabel.text = atm.distanceText(in: locale)
        let state: LocalizedStringResource =
            atm.isAvailable ? .login("atms.available") : .login("atms.out-of-service")
        stateBadge.text = state.string(in: locale)
        stateBadge.style = atm.isAvailable ? .positive : .negative
        // VoiceOver reads the row as one element instead of four loose texts.
        isAccessibilityElement = true
        accessibilityLabel = [nameLabel, addressLabel, distanceLabel, stateBadge]
            .compactMap(\.text).joined(separator: ", ")
    }

    // MARK: Layout

    private func buildLayout() {
        for (line, views) in [(topLine, [nameLabel, distanceLabel]), (bottomLine, [addressLabel, stateBadge])] {
            views.forEach(line.addArrangedSubview)
            line.spacing = Spacing.small
            // The left text wraps; the distance and the state keep their width.
            views[1].setContentCompressionResistancePriority(.required, for: .horizontal)
            views[1].setContentHuggingPriority(.required, for: .horizontal)
        }
        let lines = UIStackView(arrangedSubviews: [topLine, bottomLine])
        lines.axis = .vertical
        lines.spacing = Spacing.extraSmall

        let row = UIStackView(arrangedSubviews: [Self.makeIcon(), lines])
        row.alignment = .center
        row.spacing = 12
        row.translatesAutoresizingMaskIntoConstraints = false
        contentView.addSubview(row)
        NSLayoutConstraint.activate([
            row.topAnchor.constraint(equalTo: contentView.topAnchor, constant: 14),
            row.bottomAnchor.constraint(equalTo: contentView.bottomAnchor, constant: -14),
            row.leadingAnchor.constraint(equalTo: contentView.leadingAnchor, constant: Spacing.medium),
            row.trailingAnchor.constraint(equalTo: contentView.trailingAnchor, constant: -Spacing.medium),
        ])
    }

    private func arrangeForTextSize() {
        let isLarge = traitCollection.preferredContentSizeCategory.isAccessibilityCategory
        for line in [topLine, bottomLine] {
            line.axis = isLarge ? .vertical : .horizontal
            line.alignment = isLarge ? .leading : .center
        }
    }

    private static func makeIcon() -> UIView {
        let icon = UIImageView(image: .mapPin)
        icon.tintColor = ColorToken.ink.uiColor
        icon.contentMode = .center
        icon.backgroundColor = ColorToken.soft.uiColor
        icon.layer.cornerRadius = 12
        icon.layer.cornerCurve = .continuous
        NSLayoutConstraint.activate([
            icon.widthAnchor.constraint(equalToConstant: 40),
            icon.heightAnchor.constraint(equalToConstant: 40),
        ])
        return icon
    }
}

extension UIImage {
    /// The outlined map pin of the mockup; SF Symbols only has it filled or as a pushpin.
    fileprivate static let mapPin: UIImage = {
        let size = CGSize(width: 16, height: 18)
        return UIGraphicsImageRenderer(size: size).image { _ in
            let pin = UIBezierPath()
            pin.move(to: CGPoint(x: 8, y: 17))
            pin.addCurve(
                to: CGPoint(x: 2, y: 7), controlPoint1: CGPoint(x: 5.5, y: 14.5),
                controlPoint2: CGPoint(x: 2, y: 10.5))
            pin.addArc(
                withCenter: CGPoint(x: 8, y: 7), radius: 6, startAngle: .pi, endAngle: 0, clockwise: true)
            pin.addCurve(
                to: CGPoint(x: 8, y: 17), controlPoint1: CGPoint(x: 14, y: 10.5),
                controlPoint2: CGPoint(x: 10.5, y: 14.5))
            pin.close()
            let hole = UIBezierPath(ovalIn: CGRect(x: 6, y: 5, width: 4, height: 4))
            for path in [pin, hole] {
                path.lineWidth = 1.6
                path.lineJoinStyle = .round
                path.stroke()
            }
        }
        .withRenderingMode(.alwaysTemplate)
    }()
}

/// The rounded state label ("Available", "Out of service").
final class BadgeLabel: UILabel {
    enum Style { case positive, negative }

    private static let insets = UIEdgeInsets(top: 3, left: 9, bottom: 3, right: 9)

    var style = Style.positive {
        didSet { applyStyle() }
    }

    override init(frame: CGRect) {
        super.init(frame: frame)
        font = .text(11, weight: .bold, relativeTo: .caption2)
        adjustsFontForContentSizeCategory = true
        clipsToBounds = true
        applyStyle()
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { nil }

    private func applyStyle() {
        switch style {
        case .positive:
            // A light wash of the accent, so a list of badges stays quieter than the main action.
            backgroundColor = ColorToken.accent.uiColor.withAlphaComponent(0.2)
            layer.borderColor = ColorToken.accent.uiColor.withAlphaComponent(0.7).cgColor
            layer.borderWidth = 1
            textColor = ColorToken.ink.uiColor
        case .negative:
            backgroundColor = ColorToken.dangerSurface.uiColor
            layer.borderWidth = 0
            textColor = ColorToken.danger.uiColor
        }
    }

    override var intrinsicContentSize: CGSize {
        let size = super.intrinsicContentSize
        return CGSize(
            width: size.width + Self.insets.left + Self.insets.right,
            height: size.height + Self.insets.top + Self.insets.bottom)
    }

    override func drawText(in rect: CGRect) {
        super.drawText(in: rect.inset(by: Self.insets))
    }

    override func layoutSubviews() {
        super.layoutSubviews()
        layer.cornerRadius = bounds.height / 2
    }
}

extension UILabel {
    /// A label with a design-system font and color that wraps and follows Dynamic Type.
    static func token(_ font: UIFont, color: ColorToken) -> UILabel {
        let label = UILabel()
        label.font = font
        label.textColor = color.uiColor
        label.numberOfLines = 0
        label.adjustsFontForContentSizeCategory = true
        return label
    }
}
