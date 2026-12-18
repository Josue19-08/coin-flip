import Core
import DesignSystem
import SwiftUI

/// What will be sent, before Face ID: from, to, amount and note, then "Confirm and send".
struct TransferSummaryView: View {
    let flow: TransfersFlow
    @Environment(\.locale) private var locale
    @Environment(\.timeZone) private var timeZone

    private var model: TransferModel { flow.transfer }

    var body: some View {
        VStack(spacing: Spacing.medium) {
            if let request = model.request {
                Ticket {
                    Text(money(request.amount))
                        .font(.display(36, relativeTo: .largeTitle))
                        .monospacedDigit()
                        .frame(maxWidth: .infinity)
                        .padding(.bottom, Spacing.small)
                    TicketRow(.transfers("receipt.to"), model.destinationName ?? "")
                    TicketRow(.transfers("receipt.from"), model.fromAccount?.name ?? "")
                    if let note = request.note { TicketRow(.transfers("transfer.note"), note) }
                    if model.isScheduled, model.canSchedule {
                        TicketRow(
                            .transfers("transfer.schedule.day"),
                            model.scheduledDay.formatted(
                                Date.FormatStyle(date: .long, time: .omitted, locale: locale, timeZone: timeZone)))
                    }
                }
            }
            Spacer()
            if let error = model.sendError {
                Text(error.text)
                    .font(.text(14, weight: .medium))
                    .foregroundStyle(Color.danger)
                    .multilineTextAlignment(.center)
            }
            Button {
                Task {
                    await flow.transfer.confirm(reason: reason)
                    flow.showResult()
                }
            } label: {
                if model.isSending {
                    CoinFlipLoader(size: 24, foreground: .onAction)
                } else {
                    Label {
                        // After a failure the same transfer is tried again with the same key.
                        Text(
                            LocalizedStringResource.transfers(
                                model.sendError == nil ? "summary.confirm" : "summary.retry"))
                    } icon: {
                        Image(systemName: "faceid")
                    }
                }
            }
            .buttonStyle(PrimaryButtonStyle())
            .disabled(model.isSending)
        }
        .padding(Spacing.medium)
        .background(Color.background.ignoresSafeArea())
        .navigationTitle(Text(LocalizedStringResource.transfers("summary.title")))
        .navigationBarTitleDisplayMode(.inline)
    }

    private var reason: String {
        let amount = model.request.map { money($0.amount) } ?? ""
        return String(
            localized: LocalizedStringResource.transfers("summary.reason \(amount) \(model.destinationName ?? "")"))
    }

    private func money(_ amount: Decimal) -> String {
        amount.formatted(.currency(code: model.fromAccount?.currency ?? "USD").locale(locale))
    }
}

/// "14 · Comprobante": the logo's coin, the amount and the details, with share and done.
struct ReceiptView: View {
    let flow: TransfersFlow
    @Environment(\.locale) private var locale
    @Environment(\.timeZone) private var timeZone

    var body: some View {
        if let receipt = flow.transfer.receipt {
            VStack(spacing: Spacing.medium) {
                CoinFlipLogo(height: 56, showsWordmark: false, animated: true)
                    .accessibilityHidden(true)
                Text(LocalizedStringResource.transfers("receipt.title"))
                    .font(.display(20, relativeTo: .title2))
                Ticket {
                    Text(money(receipt))
                        .font(.display(36, relativeTo: .largeTitle))
                        .monospacedDigit()
                        .frame(maxWidth: .infinity)
                        .padding(.bottom, Spacing.small)
                    TicketRow(.transfers("receipt.to"), "\(receipt.toName) •••• \(receipt.toAccountNumber.suffix(4))")
                    TicketRow(.transfers("receipt.from"), flow.transfer.fromAccount?.name ?? "")
                    TicketRow(
                        .transfers("receipt.date"),
                        receipt.createdAt.formatted(
                            Date.FormatStyle(date: .abbreviated, time: .shortened, locale: locale, timeZone: timeZone)))
                    TicketRow(.transfers("receipt.reference"), receipt.id)
                    TicketRow(
                        .transfers("receipt.status"),
                        localized: .transfers("receipt.completed"))
                }
                Label {
                    Text(LocalizedStringResource.transfers("receipt.no-duplicates"))
                } icon: {
                    Image(systemName: "checkmark.shield")
                }
                .font(.text(13))
                .foregroundStyle(Color.muted)
                Spacer()
                ShareLink(item: shareText(receipt)) {
                    Text(LocalizedStringResource.transfers("receipt.share"))
                }
                .buttonStyle(SecondaryButtonStyle())
                Button(LocalizedStringResource.transfers("receipt.done")) { flow.finish() }
                    .buttonStyle(PrimaryButtonStyle())
            }
            .padding(Spacing.medium)
            .background(Color.background.ignoresSafeArea())
            .navigationBarBackButtonHidden()
            .navigationBarTitleDisplayMode(.inline)
        }
    }

    private func money(_ receipt: TransferReceipt) -> String {
        receipt.amount.formatted(.currency(code: receipt.currency).locale(locale))
    }

    private func shareText(_ receipt: TransferReceipt) -> String {
        String(
            localized: LocalizedStringResource.transfers(
                "receipt.share.text \(money(receipt)) \(receipt.toName) \(receipt.id)"))
    }
}

/// A white card with rows, like a paper receipt.
struct Ticket<Content: View>: View {
    @ViewBuilder var content: Content

    var body: some View {
        VStack(spacing: Spacing.small + 4) { content }
            .padding(Spacing.medium + 4)
            .frame(maxWidth: .infinity)
            .background(Color.surface, in: RoundedRectangle(cornerRadius: 24))
    }
}

struct TicketRow: View {
    let title: LocalizedStringResource
    let value: Text

    init(_ title: LocalizedStringResource, _ value: String) {
        self.title = title
        self.value = Text(verbatim: value)
    }

    /// A translated value, resolved in the screen's language.
    init(_ title: LocalizedStringResource, localized value: LocalizedStringResource) {
        self.title = title
        self.value = Text(value)
    }

    var body: some View {
        HStack(alignment: .firstTextBaseline) {
            Text(title).foregroundStyle(Color.muted)
            Spacer()
            value.foregroundStyle(Color.ink).multilineTextAlignment(.trailing)
        }
        .font(.text(15))
        .accessibilityElement(children: .combine)
    }
}
