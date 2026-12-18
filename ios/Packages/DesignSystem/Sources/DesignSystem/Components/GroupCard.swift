import SwiftUI

/// A white rounded group of rows on the page colour: the mockups' replacement for the system
/// `Form`/`List` look. Separate rows with `GroupDivider`.
public struct GroupCard<Content: View>: View {
    private let content: Content

    public init(@ViewBuilder content: () -> Content) {
        self.content = content()
    }

    public var body: some View {
        VStack(alignment: .leading, spacing: 0) { content }
            .padding(.horizontal, Spacing.medium)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(Color.surface, in: RoundedRectangle(cornerRadius: Radius.card, style: .continuous))
    }
}

/// The thin line between two rows of a `GroupCard`.
public struct GroupDivider: View {
    public init() {}

    public var body: some View {
        Rectangle().fill(Color.line).frame(height: 1)
    }
}

/// The small uppercase title above a `GroupCard` ("AJUSTES DE LA TARJETA").
public struct GroupHeader: View {
    private let title: LocalizedStringResource

    public init(_ title: LocalizedStringResource) {
        self.title = title
    }

    public var body: some View {
        Text(title)
            .textCase(.uppercase)
            .font(.text(13, weight: .bold))
            .tracking(0.6)
            .foregroundStyle(Color.muted)
            .padding(.horizontal, Spacing.medium)
            .accessibilityAddTraits(.isHeader)
    }
}

/// A border drawn as two filled shapes: stroked shapes leave stray lines in snapshot images.
public struct FilledBorder<S: InsettableShape>: View {
    private let shape: S
    private let fill: Color
    private let border: Color

    public init(_ shape: S, fill: Color, border: Color = .line) {
        self.shape = shape
        self.fill = fill
        self.border = border
    }

    public var body: some View {
        ZStack {
            shape.fill(border)
            shape.inset(by: 1).fill(fill)
        }
    }
}
