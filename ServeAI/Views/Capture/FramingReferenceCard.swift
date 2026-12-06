import SwiftUI

struct FramingReferenceCard: View {
    let angle: CameraAngle

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(alignment: .firstTextBaseline) {
                Text("Framing guide")
                    .font(ServeAITheme.body(.subheadline, size: 15, weight: .semibold))
                    .foregroundStyle(ServeAITheme.ink)
                Spacer()
                Text(angle == .side ? "SIDE-ON VIEW" : "REAR VIEW")
                    .font(ServeAITheme.mono(.caption2, size: 9, bold: true))
                    .tracking(0.6)
                    .foregroundStyle(ServeAITheme.brand)
            }

            HStack(spacing: 12) {
                framingTile(
                    title: "Good framing",
                    caption: "25% open headroom above head",
                    symbol: "checkmark.circle.fill",
                    accent: ServeAITheme.brand,
                    isGood: true
                )
                framingTile(
                    title: "Too close",
                    caption: "Racket clips top border",
                    symbol: "xmark.circle.fill",
                    accent: ServeAITheme.pink,
                    isGood: false
                )
            }

            VStack(alignment: .leading, spacing: 6) {
                Text(angleSummary)
                    .font(ServeAITheme.body(.caption, size: 12, weight: .medium))
                    .foregroundStyle(ServeAITheme.ink)
                    .lineSpacing(3)
                Text("Stand 10–15 ft back with the phone stationary and ~25% open headroom above your head. Record at 60 fps or iPhone Slo-Mo (120/240 fps) so ball contact doesn’t fall between frames.")
                    .font(ServeAITheme.body(.caption, size: 12))
                    .foregroundStyle(ServeAITheme.mutedInk)
                    .lineSpacing(3)
            }
        }
        .serveAISurface()
        .accessibilityElement(children: .combine)
        .accessibilityLabel("Framing guide for \(angle.title). \(angleSummary) Good framing leaves 25 percent open headroom above your head and keeps both feet inside the bottom border. Record at 60 frames per second or iPhone slow motion for sharper contact timing.")
    }

    private var angleSummary: String {
        switch angle {
        case .side:
            "Side view is clearest for ball toss, knee loading, leg drive, and contact."
        case .rear:
            "Rear view adds trophy shoulder-line tilt (forward knee bend is foreshortened from behind)."
        }
    }

    private func framingTile(
        title: String,
        caption: String,
        symbol: String,
        accent: Color,
        isGood: Bool
    ) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            ZStack {
                RoundedRectangle(cornerRadius: 10, style: .continuous)
                    .fill(ServeAITheme.deepSurface)

                if isGood {
                    VStack(spacing: 0) {
                        HStack {
                            Text("HEADROOM")
                                .font(ServeAITheme.mono(.caption2, size: 7.5, bold: true))
                                .tracking(0.5)
                                .foregroundStyle(ServeAITheme.brand.opacity(0.85))
                            Spacer()
                        }
                        .padding(.horizontal, 8)
                        .padding(.top, 7)

                        Rectangle()
                            .stroke(ServeAITheme.brand.opacity(0.35), style: StrokeStyle(lineWidth: 1, dash: [4, 4]))
                            .frame(height: 1)
                            .padding(.top, 10)

                        Spacer()

                        Image(systemName: "figure.tennis")
                            .font(.system(size: 42, weight: .light))
                            .foregroundStyle(ServeAITheme.ink.opacity(0.9))

                        Spacer(minLength: 10)

                        Rectangle()
                            .fill(ServeAITheme.separator)
                            .frame(height: 1)
                            .padding(.horizontal, 12)
                            .padding(.bottom, 10)
                    }
                } else {
                    ZStack(alignment: .top) {
                        Image(systemName: "figure.tennis")
                            .font(.system(size: 68, weight: .light))
                            .foregroundStyle(ServeAITheme.mutedInk.opacity(0.82))
                            .offset(y: -14)

                        VStack(spacing: 0) {
                            Rectangle()
                                .fill(ServeAITheme.pink)
                                .frame(height: 3)
                            HStack {
                                Text("CLIPPED TOP")
                                    .font(ServeAITheme.mono(.caption2, size: 7.5, bold: true))
                                    .tracking(0.5)
                                    .foregroundStyle(ServeAITheme.pink)
                                Spacer()
                            }
                            .padding(.horizontal, 8)
                            .padding(.top, 5)
                            Spacer()
                        }
                    }
                }
            }
            .frame(height: 112)
            .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
            .overlay {
                RoundedRectangle(cornerRadius: 10, style: .continuous)
                    .stroke(accent.opacity(0.34), lineWidth: 1)
            }

            Label(title, systemImage: symbol)
                .font(ServeAITheme.body(.caption, size: 12, weight: .semibold))
                .foregroundStyle(accent)

            Text(caption)
                .font(ServeAITheme.body(.caption2, size: 11))
                .foregroundStyle(ServeAITheme.mutedInk)
                .lineLimit(2)
                .fixedSize(horizontal: false, vertical: true)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

#Preview {
    FramingReferenceCard(angle: .side)
        .padding()
        .serveAIBackground()
}
