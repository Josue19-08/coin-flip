import DesignSystem
import SwiftUI
import UIKit
import UniformTypeIdentifiers

/// The receipt as a PNG, ready for the share sheet.
struct ReceiptPicture: Transferable {
    let png: Data

    static var transferRepresentation: some TransferRepresentation {
        DataRepresentation(exportedContentType: .png) { $0.png }
    }
}

/// What the share button needs: the file and a thumbnail for the sheet.
struct RenderedReceipt {
    let picture: ReceiptPicture
    let preview: Image
}

/// "Completed" with a check, in the brand's lime.
struct StatusPill: View {
    var body: some View {
        Label {
            Text(LocalizedStringResource.transfers("receipt.completed"))
        } icon: {
            Image(systemName: "checkmark.circle.fill")
        }
        .font(.text(13, weight: .semibold))
        .foregroundStyle(Color.onAccent)
        .padding(.horizontal, Spacing.small + 4)
        .padding(.vertical, 6)
        .background(Color.accent, in: Capsule())
        .accessibilityLabel(
            Text(LocalizedStringResource.transfers("receipt.status"))
                + Text(verbatim: ": ")
                + Text(LocalizedStringResource.transfers("receipt.completed")))
    }
}

/// A dashed tear line with a half-circle notch cut into each edge of the paper.
struct Perforation: View {
    var body: some View {
        HStack(spacing: Spacing.small) {
            Circle().fill(Color.background).frame(width: 22, height: 22).offset(x: -11 - Spacing.small)
            Line()
                .stroke(Color.line, style: StrokeStyle(lineWidth: 1.5, dash: [6, 5]))
                .frame(height: 1)
            Circle().fill(Color.background).frame(width: 22, height: 22).offset(x: 11 + Spacing.small)
        }
        .padding(.horizontal, -Spacing.large + Spacing.small)
        .accessibilityHidden(true)
    }

    private struct Line: Shape {
        func path(in rect: CGRect) -> Path {
            Path { path in
                path.move(to: CGPoint(x: rect.minX, y: rect.midY))
                path.addLine(to: CGPoint(x: rect.maxX, y: rect.midY))
            }
        }
    }
}

/// Paper with rounded top corners and a torn, zigzag bottom edge.
struct ReceiptPaperShape: Shape {
    var toothWidth: CGFloat = 14
    var toothHeight: CGFloat = 8
    var cornerRadius: CGFloat = 24

    func path(in rect: CGRect) -> Path {
        Path { path in
            let bottom = rect.maxY - toothHeight
            path.move(to: CGPoint(x: rect.minX, y: bottom))
            path.addLine(to: CGPoint(x: rect.minX, y: rect.minY + cornerRadius))
            path.addQuadCurve(
                to: CGPoint(x: rect.minX + cornerRadius, y: rect.minY), control: CGPoint(x: rect.minX, y: rect.minY))
            path.addLine(to: CGPoint(x: rect.maxX - cornerRadius, y: rect.minY))
            path.addQuadCurve(
                to: CGPoint(x: rect.maxX, y: rect.minY + cornerRadius), control: CGPoint(x: rect.maxX, y: rect.minY))
            path.addLine(to: CGPoint(x: rect.maxX, y: bottom))
            let teeth = max(1, Int((rect.width / toothWidth).rounded()))
            let step = rect.width / CGFloat(teeth)
            for index in 0..<teeth {
                let right = rect.maxX - CGFloat(index) * step
                path.addLine(to: CGPoint(x: right - step / 2, y: rect.maxY))
                path.addLine(to: CGPoint(x: right - step, y: bottom))
            }
            path.closeSubpath()
        }
    }
}

/// A decorative barcode drawn from the reference, so each receipt gets its own.
struct Barcode: View {
    let seed: String

    var body: some View {
        Canvas { context, size in
            let widths = Self.bars(for: seed)
            let total = widths.reduce(0, +)
            let unit = size.width / CGFloat(total)
            var x: CGFloat = 0
            for (index, width) in widths.enumerated() {
                let barWidth = CGFloat(width) * unit
                if index.isMultiple(of: 2) {
                    context.fill(
                        Path(CGRect(x: x, y: 0, width: barWidth, height: size.height)), with: .color(.ink))
                }
                x += barWidth
            }
        }
    }

    /// Alternating bar and gap widths (1–3 units) from the seed's bytes.
    static func bars(for seed: String) -> [Int] {
        let bytes = Array(seed.utf8)
        guard !bytes.isEmpty else { return [1] }
        return (0..<60).map { index in
            let byte = Int(bytes[index % bytes.count]) &+ index &* 7
            return 1 + byte % 3
        }
    }
}

struct TicketRow: View {
    let title: LocalizedStringResource
    let value: Text
    let detail: String?

    init(_ title: LocalizedStringResource, _ value: String, detail: String? = nil) {
        self.title = title
        self.value = Text(verbatim: value)
        self.detail = detail
    }

    var body: some View {
        HStack(alignment: .firstTextBaseline) {
            Text(title).foregroundStyle(Color.muted)
            Spacer(minLength: Spacing.medium)
            VStack(alignment: .trailing, spacing: 2) {
                value
                    .font(.text(15, weight: .semibold))
                    .foregroundStyle(Color.ink)
                    .multilineTextAlignment(.trailing)
                if let detail {
                    Text(verbatim: detail)
                        .font(.text(13))
                        .monospacedDigit()
                        .foregroundStyle(Color.muted)
                }
            }
        }
        .font(.text(15))
        .accessibilityElement(children: .combine)
    }
}
