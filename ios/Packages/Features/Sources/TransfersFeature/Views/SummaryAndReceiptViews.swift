import Core
import DesignSystem
import SwiftUI

/// "12 · Confirmar": from → to, the amount, and a Face ID card that sends it.
struct TransferSummaryView: View {
    let flow: TransfersFlow
    @Environment(\.locale) private var locale
    @Environment(\.timeZone) private var timeZone
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    private var model: TransferModel { flow.transfer }

    var body: some View {
        ScrollView {
            VStack(spacing: Spacing.large) {
                if let request = model.request {
                    route
                    VStack(spacing: Spacing.small) {
                        Text(money(request.amount))
                            .font(.display(44, relativeTo: .largeTitle))
                            .monospacedDigit()
                            .minimumScaleFactor(0.6)
                            .lineLimit(1)
                        Text(verbatim: details(note: request.note))
                            .font(.text(15))
                            .foregroundStyle(Color.muted)
                            .multilineTextAlignment(.center)
                    }
                }
            }
            .padding(Spacing.medium)
            // With the largest text the card would cover who gets the money and how much.
            if dynamicTypeSize.isAccessibilitySize { faceIDCard }
        }
        .scrollBounceBehavior(.basedOnSize)
        .safeAreaInset(edge: .bottom) {
            if !dynamicTypeSize.isAccessibilitySize { faceIDCard }
        }
        .background(Color.background.ignoresSafeArea())
        .navigationTitle(Text(LocalizedStringResource.transfers("summary.title")))
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .principal) {
                Text(LocalizedStringResource.transfers("summary.title"))
                    .font(.text(17, weight: .semibold))
                    .foregroundStyle(Color.ink)
                    .accessibilityAddTraits(.isHeader)
            }
        }
        .toolbar(flow.showsProcessing ? .hidden : .automatic, for: .navigationBar, .tabBar)
    }

    /// From on the left, to on the right, a lime arrow between them.
    private var route: some View {
        let layout =
            dynamicTypeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: Spacing.medium))
            : AnyLayout(HStackLayout(spacing: Spacing.small))
        return layout {
            endpoint(
                .transfers("receipt.from"), model.fromAccount?.name, model.fromAccount?.number, alignment: .leading)
            Image(systemName: dynamicTypeSize.isAccessibilitySize ? "arrow.down" : "arrow.right")
                .font(.system(size: 17, weight: .bold))
                .foregroundStyle(Color.onAccent)
                .frame(width: 44, height: 44)
                .background(Color.accent, in: Circle())
                .accessibilityHidden(true)
            endpoint(
                .transfers("receipt.to"), model.destinationName, model.destinationNumber,
                alignment: dynamicTypeSize.isAccessibilitySize ? .leading : .trailing)
        }
        .padding(Spacing.medium + 4)
        .frame(maxWidth: .infinity)
        .background(Color.surface, in: RoundedRectangle(cornerRadius: 24))
        .overlay(RoundedRectangle(cornerRadius: 24).strokeBorder(Color.line))
    }

    private func endpoint(
        _ title: LocalizedStringResource, _ name: String?, _ number: String?, alignment: HorizontalAlignment
    ) -> some View {
        VStack(alignment: alignment, spacing: 2) {
            Text(title)
                .font(.text(14))
                .foregroundStyle(Color.muted)
            Text(verbatim: name ?? "")
                .font(.text(17, weight: .semibold))
                .foregroundStyle(Color.ink)
            if let number {
                Text(verbatim: flow.masker.maskedAccountNumber(number))
                    .font(.text(15))
                    .monospacedDigit()
                    .foregroundStyle(Color.muted)
            }
        }
        .frame(maxWidth: .infinity, alignment: Alignment(horizontal: alignment, vertical: .center))
        .accessibilityElement(children: .combine)
    }

    /// The bottom card: Face ID, what it authorises, the send button and the no-duplicates note.
    private var faceIDCard: some View {
        VStack(spacing: Spacing.medium) {
            VStack(spacing: Spacing.medium) {
                Image(systemName: "faceid")
                    .font(.system(size: 40, weight: .regular))
                    .foregroundStyle(Color.onHero)
                    .frame(width: 84, height: 84)
                    .background(Color.hero, in: RoundedRectangle(cornerRadius: 24))
                    .padding(6)
                    .background(Color.soft, in: RoundedRectangle(cornerRadius: 30))
                    .accessibilityHidden(true)
                VStack(spacing: Spacing.small) {
                    Text(LocalizedStringResource.transfers("summary.faceid.title"))
                        .font(.display(22, relativeTo: .title2))
                        .multilineTextAlignment(.center)
                    Text(LocalizedStringResource.transfers("summary.faceid.body \(amountText)"))
                        .font(.text(15))
                        .foregroundStyle(Color.muted)
                        .multilineTextAlignment(.center)
                }
                if let error = model.sendError {
                    Text(error.text)
                        .font(.text(14, weight: .medium))
                        .foregroundStyle(Color.danger)
                        .multilineTextAlignment(.center)
                }
                Button {
                    Task { await flow.send(reason: reason) }
                } label: {
                    Label {
                        // After a failure the same transfer is tried again with the same key.
                        Text(
                            LocalizedStringResource.transfers(
                                model.sendError == nil ? "summary.confirm" : "summary.retry"))
                    } icon: {
                        Image(systemName: "faceid")
                    }
                }
                .buttonStyle(PrimaryButtonStyle())
                .disabled(flow.showsProcessing)
            }
            .padding(Spacing.large)
            .frame(maxWidth: .infinity)
            .background(Color.surface, in: RoundedRectangle(cornerRadius: 32))
            .overlay(RoundedRectangle(cornerRadius: 32).strokeBorder(Color.line))
            .shadow(color: .black.opacity(0.06), radius: 20, y: 8)
            Label {
                Text(LocalizedStringResource.transfers("receipt.no-duplicates"))
            } icon: {
                Image(systemName: "shield")
            }
            .font(.text(13))
            .foregroundStyle(Color.muted)
        }
        .padding(.horizontal, Spacing.medium)
        .padding(.bottom, Spacing.small)
    }

    /// "Travel fund · No fee · Instant", or the chosen day when it is scheduled.
    private func details(note: String?) -> String {
        var parts: [String] = []
        if let note { parts.append(note) }
        parts.append(LocalizedStringResource.transfers("summary.no-fee").string(in: locale))
        if model.isScheduled, model.canSchedule {
            parts.append(
                model.scheduledDay.formatted(
                    Date.FormatStyle(date: .long, time: .omitted, locale: locale, timeZone: timeZone)))
        } else {
            parts.append(LocalizedStringResource.transfers("summary.instant").string(in: locale))
        }
        return parts.joined(separator: " · ")
    }

    private var amountText: String { model.request.map { money($0.amount) } ?? "" }

    private var reason: String {
        String(
            localized: LocalizedStringResource.transfers("summary.reason \(amountText) \(model.destinationName ?? "")"))
    }

    private func money(_ amount: Decimal) -> String {
        amount.formatted(.currency(code: model.fromAccount?.currency ?? "USD").locale(locale))
    }
}

/// "14 · Comprobante": a paper receipt that prints in, with share and done below it.
struct ReceiptView: View {
    let flow: TransfersFlow
    /// Off in snapshot tests, which capture the first frame.
    var printsIn = true
    @Environment(\.locale) private var locale
    @Environment(\.timeZone) private var timeZone
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.displayScale) private var displayScale
    @State private var printed = false
    @State private var sharedReceipt: RenderedReceipt?

    var body: some View {
        if let receipt = flow.transfer.receipt {
            ScrollView {
                paper(receipt, animated: printsIn)
                    .padding(.horizontal, Spacing.medium)
                    .padding(.top, Spacing.small)
                    .padding(.bottom, Spacing.large)
                    // The receipt slides out of the top, like paper from a printer.
                    .offset(y: isPrinted ? 0 : -40)
                    .opacity(isPrinted ? 1 : 0)
            }
            .scrollBounceBehavior(.basedOnSize)
            .safeAreaInset(edge: .bottom) {
                VStack(spacing: Spacing.small + 4) {
                    shareButton(receipt)
                        .buttonStyle(SecondaryButtonStyle())
                    Button(LocalizedStringResource.transfers("receipt.done")) { flow.finish() }
                        .buttonStyle(PrimaryButtonStyle())
                }
                .padding(.horizontal, Spacing.medium)
                .padding(.vertical, Spacing.small)
                .background(Color.background)
            }
            .background(Color.background.ignoresSafeArea())
            .navigationBarBackButtonHidden()
            .navigationBarTitleDisplayMode(.inline)
            .onAppear {
                withAnimation(.spring(duration: 0.7, bounce: 0.2).delay(0.1)) { printed = true }
            }
            .task { sharedReceipt = renderedReceipt(receipt) }
        }
    }

    /// Shares the receipt as a picture; until it is drawn (a few milliseconds), as text.
    @ViewBuilder private func shareButton(_ receipt: TransferReceipt) -> some View {
        let label = Label {
            Text(LocalizedStringResource.transfers("receipt.share"))
        } icon: {
            Image(systemName: "square.and.arrow.up")
        }
        if let sharedReceipt {
            ShareLink(
                item: sharedReceipt.picture,
                preview: SharePreview(
                    LocalizedStringResource.transfers("receipt.title").string(in: locale),
                    image: sharedReceipt.preview)
            ) { label }
        } else {
            ShareLink(item: shareText(receipt)) { label }
        }
    }

    /// The paper on the app's background, always in light colours, drawn as a PNG.
    private func renderedReceipt(_ receipt: TransferReceipt) -> RenderedReceipt? {
        let picture = paper(receipt, animated: false)
            .padding(Spacing.large)
            .frame(width: 390)
            .background(Color.background)
            .environment(\.colorScheme, .light)
            .environment(\.locale, locale)
            .environment(\.timeZone, timeZone)
        let renderer = ImageRenderer(content: picture)
        renderer.scale = displayScale
        guard let image = renderer.uiImage, let png = image.pngData() else { return nil }
        return RenderedReceipt(picture: ReceiptPicture(png: png), preview: Image(uiImage: image))
    }

    private var isPrinted: Bool { printed || reduceMotion || !printsIn }

    private func paper(_ receipt: TransferReceipt, animated: Bool) -> some View {
        VStack(spacing: 0) {
            header(receipt, animated: animated).padding(.vertical, Spacing.large)
            Perforation()
            details(receipt).padding(.vertical, Spacing.large)
            Perforation()
            footer(receipt)
                .padding(.top, Spacing.large)
                .padding(.bottom, Spacing.large + 10)
        }
        .padding(.horizontal, Spacing.large)
        .frame(maxWidth: .infinity)
        .background(Color.surface, in: ReceiptPaperShape())
        .compositingGroup()
        .shadow(color: .black.opacity(0.08), radius: 18, y: 10)
    }

    /// The logo, "Transfer sent", the amount and its status.
    private func header(_ receipt: TransferReceipt, animated: Bool) -> some View {
        VStack(spacing: Spacing.small + 4) {
            CoinFlipLogo(height: 52, showsWordmark: false, animated: animated)
                .accessibilityHidden(true)
                .padding(.bottom, Spacing.extraSmall)
            Text(LocalizedStringResource.transfers("receipt.kind"))
                .font(.text(12, weight: .semibold))
                .textCase(.uppercase)
                .tracking(1.2)
                .foregroundStyle(Color.muted)
            Text(LocalizedStringResource.transfers("receipt.title"))
                .font(.display(22, relativeTo: .title2))
                .multilineTextAlignment(.center)
            Text(money(receipt))
                .font(.display(44, relativeTo: .largeTitle))
                .monospacedDigit()
                .minimumScaleFactor(0.6)
                .lineLimit(1)
            StatusPill()
        }
    }

    /// Who received it, where it came from, the note and when.
    private func details(_ receipt: TransferReceipt) -> some View {
        VStack(spacing: Spacing.medium) {
            TicketRow(
                .transfers("receipt.to"), receipt.toName,
                detail: flow.masker.maskedAccountNumber(receipt.toAccountNumber))
            TicketRow(
                .transfers("receipt.from"), flow.transfer.fromAccount?.name ?? "",
                detail: flow.transfer.fromAccount.map { flow.masker.maskedAccountNumber($0.number) })
            if let note = flow.transfer.request?.note {
                TicketRow(.transfers("transfer.note"), note)
            }
            TicketRow(
                .transfers("receipt.date"),
                receipt.createdAt.formatted(
                    Date.FormatStyle(date: .abbreviated, time: .shortened, locale: locale, timeZone: timeZone)))
        }
    }

    /// The barcode and the reference, which support asks for.
    private func footer(_ receipt: TransferReceipt) -> some View {
        VStack(spacing: Spacing.small + 4) {
            Barcode(seed: receipt.id)
                .frame(height: 48)
                .accessibilityHidden(true)
            HStack {
                Text(LocalizedStringResource.transfers("receipt.reference"))
                    .foregroundStyle(Color.muted)
                Spacer()
                Text(verbatim: receipt.id)
                    .font(.system(size: 14, weight: .medium, design: .monospaced))
                    .foregroundStyle(Color.ink)
                    .textSelection(.enabled)
            }
            .font(.text(14))
            .accessibilityElement(children: .combine)
            Label {
                Text(LocalizedStringResource.transfers("receipt.no-duplicates"))
            } icon: {
                Image(systemName: "checkmark.shield")
            }
            .font(.text(12))
            .foregroundStyle(Color.muted)
            .padding(.top, Spacing.extraSmall)
        }
    }

    private func money(_ receipt: TransferReceipt) -> String {
        receipt.amount.formatted(.currency(code: receipt.currency).locale(locale))
    }

    private func shareText(_ receipt: TransferReceipt) -> String {
        LocalizedStringResource.transfers(
            "receipt.share.text \(money(receipt)) \(receipt.toName) \(receipt.id)"
        ).string(in: locale)
    }
}
