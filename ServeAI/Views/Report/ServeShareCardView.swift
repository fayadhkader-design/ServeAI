import SwiftUI
import UIKit

enum ServeScoreGrade {
    static func letter(for score: Int) -> String {
        switch score {
        case 93...: "A+"
        case 90...: "A"
        case 87...: "A−"
        case 83...: "B+"
        case 80...: "B"
        case 77...: "B−"
        case 73...: "C+"
        case 70...: "C"
        case 67...: "C−"
        case 60...: "D"
        default: "F"
        }
    }
}

struct ServeShareCardView: View {
    let analysis: ServeAnalysis

    private var grade: String { ServeScoreGrade.letter(for: analysis.overallScore) }
    private var topStrength: CoachingInsight? { analysis.insights.first(where: { $0.severity == .strength }) }
    private var topPriority: CoachingInsight? { analysis.mainImprovement }
    private var topDrill: RecommendedDrill? { analysis.drills.first }
    private var measurablePhases: [PhaseScore] {
        analysis.phaseScores.filter { $0.score != nil }
    }
    private var thumbnailImage: UIImage? {
        analysis.thumbnailData.flatMap(UIImage.init(data:))
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 18) {
            header
            heroBand
            phaseHighlights
            coachingBlock
            if let topDrill {
                drillStrip(topDrill)
            }
            Spacer(minLength: 4)
            footer
        }
        .padding(24)
        .frame(width: 390, height: 520, alignment: .topLeading)
        .background(
            ZStack {
                ServeAITheme.background
                RadialGradient(
                    colors: [ServeAITheme.brand.opacity(0.14), .clear],
                    center: UnitPoint(x: 0.12, y: 0.08),
                    startRadius: 0,
                    endRadius: 300
                )
            }
        )
        .foregroundStyle(ServeAITheme.ink)
    }

    private var header: some View {
        HStack {
            HStack(spacing: 8) {
                Circle()
                    .fill(ServeAITheme.brand)
                    .frame(width: 8, height: 8)
                Text("ServeAI")
                    .font(ServeAITheme.display(.headline, size: 17))
                    .foregroundStyle(ServeAITheme.ink)
            }
            Spacer()
            Text("ON-DEVICE REVIEW")
                .font(ServeAITheme.mono(.caption2, size: 9, bold: true))
                .tracking(0.8)
                .foregroundStyle(ServeAITheme.brand)
                .padding(.horizontal, 9)
                .padding(.vertical, 5)
                .background(ServeAITheme.surface, in: Capsule())
        }
    }

    private var heroBand: some View {
        HStack(alignment: .center, spacing: 16) {
            VStack(alignment: .leading, spacing: 8) {
                HStack(alignment: .firstTextBaseline, spacing: 4) {
                    Text("\(analysis.overallScore)")
                        .font(ServeAITheme.display(.largeTitle, size: 62))
                        .tracking(-2)
                        .foregroundStyle(ServeAITheme.ink)
                    Text("/100")
                        .font(ServeAITheme.body(.subheadline, size: 15, weight: .medium))
                        .foregroundStyle(ServeAITheme.mutedInk)
                }

                HStack(spacing: 8) {
                    Text("Grade \(grade)")
                        .font(ServeAITheme.body(.subheadline, size: 13, weight: .semibold))
                        .foregroundStyle(ServeAITheme.brand)
                    Text("·")
                        .foregroundStyle(ServeAITheme.faintInk)
                    Text("\(analysis.cameraAngle.title)")
                        .font(ServeAITheme.body(.caption, size: 12))
                        .foregroundStyle(ServeAITheme.mutedInk)
                }

                Text("\(analysis.confidence.evidenceQualityTitle) · \(analysis.skillLevel.title)")
                    .font(ServeAITheme.mono(.caption2, size: 9.5, bold: true))
                    .foregroundStyle(ServeAITheme.faintInk)
            }

            Spacer(minLength: 0)

            if let thumbnailImage {
                Image(uiImage: thumbnailImage)
                    .resizable()
                    .scaledToFill()
                    .frame(width: 86, height: 112)
                    .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                    .overlay {
                        RoundedRectangle(cornerRadius: 12, style: .continuous)
                            .stroke(ServeAITheme.separator)
                    }
            }
        }
        .padding(.bottom, 14)
        .overlay(alignment: .bottom) {
            Rectangle().fill(ServeAITheme.separator).frame(height: 1)
        }
    }

    private var phaseHighlights: some View {
        HStack(spacing: 10) {
            if let best = analysis.highestScoringPhase, let bestScore = best.score {
                highlightPill(
                    label: "STRONGEST PHASE",
                    title: best.phase.shortTitle,
                    value: "\(bestScore)/100",
                    accent: ServeAITheme.brand
                )
            }
            if let focus = topPriority {
                let focusScore = analysis.phaseScores.first(where: { $0.phase == focus.relatedPhase })?.score
                highlightPill(
                    label: "NEXT FOCUS",
                    title: focus.relatedPhase.shortTitle,
                    value: focusScore.map { "\($0)/100" } ?? "Priority",
                    accent: ServeAITheme.orange
                )
            } else if measurablePhases.isEmpty {
                highlightPill(
                    label: "PHASES READ",
                    title: "Limited view",
                    value: "0/10",
                    accent: ServeAITheme.mutedInk
                )
            }
        }
    }

    private func highlightPill(label: String, title: String, value: String, accent: Color) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(label)
                .font(ServeAITheme.mono(.caption2, size: 8.5, bold: true))
                .tracking(0.6)
                .foregroundStyle(accent)
            HStack(alignment: .firstTextBaseline) {
                Text(title)
                    .font(ServeAITheme.body(.subheadline, size: 13, weight: .semibold))
                    .foregroundStyle(ServeAITheme.ink)
                    .lineLimit(1)
                Spacer(minLength: 4)
                Text(value)
                    .font(ServeAITheme.mono(.caption, size: 11, bold: true))
                    .foregroundStyle(ServeAITheme.mutedInk)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(12)
        .background(ServeAITheme.surface, in: RoundedRectangle(cornerRadius: 10, style: .continuous))
        .overlay {
            RoundedRectangle(cornerRadius: 10, style: .continuous)
                .stroke(ServeAITheme.separator)
        }
    }

    private var coachingBlock: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text("COACH’S READ")
                .font(ServeAITheme.mono(.caption2, size: 9, bold: true))
                .tracking(0.8)
                .foregroundStyle(ServeAITheme.brand)
            Text(topPriority?.title ?? topStrength?.title ?? "Capture a clear full-body serve")
                .font(ServeAITheme.display(.headline, size: 19))
                .foregroundStyle(ServeAITheme.ink)
                .lineLimit(2)
            Text(topPriority?.correction ?? topStrength?.observation ?? "Keep the phone stable from a side or rear view for stronger phase visibility.")
                .font(ServeAITheme.body(.subheadline, size: 13))
                .foregroundStyle(ServeAITheme.mutedInk)
                .lineSpacing(3)
                .lineLimit(3)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func drillStrip(_ drill: RecommendedDrill) -> some View {
        HStack(spacing: 10) {
            Image(systemName: "figure.tennis")
                .font(.system(size: 16, weight: .semibold))
                .foregroundStyle(ServeAITheme.brand)
            VStack(alignment: .leading, spacing: 2) {
                Text("NEXT DRILL · \(drill.name)")
                    .font(ServeAITheme.body(.caption, size: 12, weight: .semibold))
                    .foregroundStyle(ServeAITheme.ink)
                    .lineLimit(1)
                Text(drill.dosage)
                    .font(ServeAITheme.body(.caption2, size: 11))
                    .foregroundStyle(ServeAITheme.mutedInk)
                    .lineLimit(1)
            }
            Spacer(minLength: 0)
        }
        .padding(12)
        .background(ServeAITheme.surface, in: RoundedRectangle(cornerRadius: 10, style: .continuous))
        .overlay {
            RoundedRectangle(cornerRadius: 10, style: .continuous)
                .stroke(ServeAITheme.separator)
        }
    }

    private var footer: some View {
        HStack {
            Text("Vision heuristic · educational estimate")
                .font(ServeAITheme.mono(.caption2, size: 9))
                .foregroundStyle(ServeAITheme.faintInk)
            Spacer()
            Text(analysis.createdAt, format: .dateTime.month(.abbreviated).day().year())
                .font(ServeAITheme.mono(.caption2, size: 9))
                .foregroundStyle(ServeAITheme.faintInk)
        }
        .padding(.top, 10)
        .overlay(alignment: .top) {
            Rectangle().fill(ServeAITheme.separator).frame(height: 1)
        }
    }
}

@MainActor
enum ServeShareCardRenderer {
    static func renderImage(for analysis: ServeAnalysis, scale: CGFloat = 3.0) -> UIImage? {
        let renderer = ImageRenderer(content: ServeShareCardView(analysis: analysis))
        renderer.scale = scale
        return renderer.uiImage
    }
}

struct ActivityShareSheet: UIViewControllerRepresentable {
    let items: [Any]

    func makeUIViewController(context: Context) -> UIActivityViewController {
        UIActivityViewController(activityItems: items, applicationActivities: nil)
    }

    func updateUIViewController(_ uiViewController: UIActivityViewController, context: Context) {}
}

#Preview {
    ServeShareCardView(analysis: MockData.analysis())
        .preferredColorScheme(.dark)
}
