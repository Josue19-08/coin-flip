import Core
import DesignSystem
import UIKit

/// "4 ATMs" on the left and "Sample data" on the right, above the rows.
final class ATMsHeaderView: UITableViewHeaderFooterView {
    let countLabel = UILabel.token(.text(13, weight: .bold, relativeTo: .footnote), color: .muted)
    private let noteLabel = UILabel.token(.text(13, weight: .bold, relativeTo: .footnote), color: .muted)
    private let row = UIStackView()

    init() {
        super.init(reuseIdentifier: nil)
        countLabel.accessibilityTraits.insert(.header)
        row.addArrangedSubview(countLabel)
        row.addArrangedSubview(noteLabel)
        row.distribution = .equalSpacing
        row.spacing = Spacing.small
        arrangeForTextSize()
        registerForTraitChanges([UITraitPreferredContentSizeCategory.self]) { (view: ATMsHeaderView, _) in
            view.arrangeForTextSize()
        }
        contentView.pin(row, insets: UIEdgeInsets(top: 8, left: Spacing.medium, bottom: 8, right: Spacing.medium))
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { nil }

    func show(count: Int, locale: Locale) {
        countLabel.text = LocalizedStringResource.login("atms.count \(count)").string(in: locale)
            .uppercased(with: locale)
        noteLabel.text = LocalizedStringResource.login("atms.sample-data").string(in: locale)
    }

    private func arrangeForTextSize() {
        row.axis = traitCollection.preferredContentSizeCategory.isAccessibilityCategory ? .vertical : .horizontal
    }
}

/// The note under the rows.
final class ATMsFooterView: UITableViewHeaderFooterView {
    private let label = UILabel.token(.text(14, relativeTo: .footnote), color: .muted)

    init() {
        super.init(reuseIdentifier: nil)
        contentView.pin(label, insets: UIEdgeInsets(top: 8, left: Spacing.medium, bottom: 8, right: Spacing.medium))
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { nil }

    func show(locale: Locale) {
        label.text = LocalizedStringResource.login("atms.footer").string(in: locale)
    }
}

extension UIView {
    fileprivate func pin(_ child: UIView, insets: UIEdgeInsets) {
        child.translatesAutoresizingMaskIntoConstraints = false
        addSubview(child)
        NSLayoutConstraint.activate([
            child.topAnchor.constraint(equalTo: topAnchor, constant: insets.top),
            child.bottomAnchor.constraint(equalTo: bottomAnchor, constant: -insets.bottom),
            child.leadingAnchor.constraint(equalTo: leadingAnchor, constant: insets.left),
            child.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -insets.right),
        ])
    }
}
