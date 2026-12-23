import Core
import DesignSystem
import UIKit

/// The list of ATMs, built in UIKit (RF-15) with a diffable data source: each change is a snapshot of
/// ids, and the table works out which rows to add, remove or move.
final class ATMsTableViewController: UITableViewController {
    private enum Section { case atms }

    private var atms: [ATM] = []
    private var locale = Locale.current
    let header = ATMsHeaderView()
    private let footer = ATMsFooterView()
    private lazy var dataSource = makeDataSource()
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
        let old = Dictionary(uniqueKeysWithValues: self.atms.map { ($0.id, $0) })
        let localeChanged = locale != self.locale
        self.atms = atms
        self.locale = locale
        header.show(count: atms.count, locale: locale)
        footer.show(locale: locale)
        var snapshot = NSDiffableDataSourceSnapshot<Section, ATM.ID>()
        snapshot.appendSections([.atms])
        snapshot.appendItems(atms.map(\.id))
        // The ids of the rows that stay are the same, so the table must be told when what they show
        // changed.
        snapshot.reconfigureItems(
            atms.filter { atm in old[atm.id].map { $0 != atm || localeChanged } ?? false }.map(\.id))
        // The first rows just appear; later changes slide, unless Reduce Motion is on.
        let animates = !old.isEmpty && view.window != nil && !UIAccessibility.isReduceMotionEnabled
        dataSource.apply(snapshot, animatingDifferences: animates)
        view.setNeedsLayout()
    }

    // MARK: Data source

    private func makeDataSource() -> UITableViewDiffableDataSource<Section, ATM.ID> {
        // `weak`: the controller owns the data source, which keeps this closure.
        UITableViewDiffableDataSource(tableView: tableView) { [weak self] tableView, indexPath, id in
            let cell = tableView.dequeueReusableCell(withIdentifier: ATMCell.reuseIdentifier, for: indexPath)
            if let self, let atm = atms.first(where: { $0.id == id }) {
                (cell as? ATMCell)?.show(atm, locale: locale)
            }
            return cell
        }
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
