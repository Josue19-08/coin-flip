import Core
import DesignSystem
import UIKit

/// The list of ATMs, built in UIKit (RF-15) with the classic data source: the table asks how many
/// rows there are and what each one shows, and `reloadData()` tells it to ask again.
final class ATMsTableViewController: UITableViewController {
    private(set) var atms: [ATM] = []
    private var locale = Locale.current
    let header = ATMsHeaderView()
    private let footer = ATMsFooterView()
    /// Heights the table was last given for the header and the footer.
    private var edgeHeights: [CGFloat] = []

    init() {
        super.init(style: .insetGrouped)
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { nil }

    override func viewDidLoad() {
        super.viewDidLoad()
        tableView.backgroundColor = ColorToken.background.uiColor
        tableView.separatorColor = ColorToken.line.uiColor
        tableView.separatorInset = UIEdgeInsets(top: 0, left: Spacing.medium, bottom: 0, right: 0)
        tableView.allowsSelection = false
        tableView.rowHeight = UITableView.automaticDimension
        tableView.estimatedRowHeight = 72
        tableView.sectionHeaderTopPadding = Spacing.small
        // The card lines up with the filter above it.
        viewRespectsSystemMinimumLayoutMargins = false
        tableView.directionalLayoutMargins = .init(
            top: 0, leading: Spacing.medium, bottom: 0, trailing: Spacing.medium)
        tableView.register(ATMCell.self, forCellReuseIdentifier: ATMCell.reuseIdentifier)
    }

    /// The header and the footer only know their final width and text size once they are on screen;
    /// if that changes their height, the table measures them again.
    override func viewDidLayoutSubviews() {
        super.viewDidLayoutSubviews()
        let heights = [height(of: header), height(of: footer)]
        guard heights != edgeHeights else { return }
        edgeHeights = heights
        UIView.performWithoutAnimation { tableView.performBatchUpdates(nil) }
    }

    /// Shows `atms` with the texts in `locale`. Does nothing when both are already on screen.
    func show(_ atms: [ATM], locale: Locale) {
        guard atms != self.atms || locale != self.locale else { return }
        self.atms = atms
        self.locale = locale
        header.show(count: atms.count, locale: locale)
        footer.show(locale: locale)
        tableView.reloadData()
    }

    // MARK: Data source

    override func tableView(_ tableView: UITableView, numberOfRowsInSection section: Int) -> Int {
        atms.count
    }

    override func tableView(_ tableView: UITableView, cellForRowAt indexPath: IndexPath) -> UITableViewCell {
        let cell = tableView.dequeueReusableCell(withIdentifier: ATMCell.reuseIdentifier, for: indexPath)
        (cell as? ATMCell)?.show(atms[indexPath.row], locale: locale)
        return cell
    }

    // MARK: Delegate

    override func tableView(_ tableView: UITableView, viewForHeaderInSection section: Int) -> UIView? { header }

    override func tableView(_ tableView: UITableView, viewForFooterInSection section: Int) -> UIView? { footer }

    override func tableView(_ tableView: UITableView, heightForHeaderInSection section: Int) -> CGFloat {
        height(of: header)
    }

    override func tableView(_ tableView: UITableView, heightForFooterInSection section: Int) -> CGFloat {
        height(of: footer)
    }

    private func height(of view: UITableViewHeaderFooterView) -> CGFloat {
        let width = tableView.bounds.width - tableView.layoutMargins.left - tableView.layoutMargins.right
        return view.contentView.systemLayoutSizeFitting(
            CGSize(width: max(width, 0), height: UIView.layoutFittingCompressedSize.height),
            withHorizontalFittingPriority: .required, verticalFittingPriority: .fittingSizeLevel
        ).height.rounded(.up)
    }
}
