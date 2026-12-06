import Charts
import SwiftUI

struct ProgressViewScreen: View {
    @Environment(\.dismiss) private var dismiss
    let analyses: [ServeAnalysis]

    @State private var selectedMetric: ProgressTrendMetric = .overall
    @State private var angleFilter: ProgressAngleFilter = .all

    private var coachingAnalyses: [ServeAnalysis] {
        analyses.filter { $0.source != .researchCapture }
    }

    private var points: [ProgressTrendPoint] {
        ProgressTrendCalculator.points(
            from: coachingAnalyses,
            metric: selectedMetric,
            angleFilter: angleFilter
        )
    }

    private var change: Int {
        ProgressTrendCalculator.delta(in: points)
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                header

                if coachingAnalyses.count < 2 {
                    EmptyStateView(
                        symbol: "chart.xyaxis.line",
                        title: "Build a baseline",
                        message: "Complete at least two serve analyses to see estimated score change over time."
                    )
                } else {
                    filterControls

                    if points.count < 2 {
                        filteredEmptyCard
                    } else {
                        trendHero
                        chart
                        recentScores
                    }

                    comparisonGuide
                }
            }
            .frame(maxWidth: 680, alignment: .leading)
            .padding(.horizontal, 20)
            .padding(.top, 12)
            .padding(.bottom, 28)
        }
        .scrollIndicators(.hidden)
        .serveAIBackground()
        .toolbar(.hidden, for: .navigationBar)
    }

    private var header: some View {
        HStack(spacing: 12) {
            Button { dismiss() } label: {
                Image(systemName: "arrow.left")
                    .frame(width: 44, height: 44)
                    .background(ServeAITheme.elevatedSurface, in: Circle())
            }
            .foregroundStyle(ServeAITheme.ink)
            .accessibilityLabel("Back")
            Text("Progress")
                .font(ServeAITheme.display(.title2, size: 25))
            Spacer()
        }
    }

    private var filterControls: some View {
        VStack(alignment: .leading, spacing: 12) {
            ScrollView(.horizontal) {
                HStack(spacing: 8) {
                    ForEach(ProgressTrendMetric.allCases) { metric in
                        Button {
                            withAnimation(.easeOut(duration: 0.18)) {
                                selectedMetric = metric
                            }
                        } label: {
                            Text(metric.title)
                                .font(ServeAITheme.body(.caption, size: 13, weight: .semibold))
                                .foregroundStyle(selectedMetric == metric ? ServeAITheme.onBrand : ServeAITheme.mutedInk)
                                .padding(.horizontal, 14)
                                .frame(minHeight: 38)
                                .background(
                                    selectedMetric == metric ? ServeAITheme.brand : ServeAITheme.surface,
                                    in: Capsule()
                                )
                                .overlay {
                                    if selectedMetric != metric {
                                        Capsule().stroke(ServeAITheme.separator)
                                    }
                                }
                        }
                        .buttonStyle(.plain)
                        .accessibilityAddTraits(selectedMetric == metric ? .isSelected : [])
                    }
                }
                .padding(.vertical, 2)
            }
            .scrollIndicators(.hidden)

            Picker("Camera angle filter", selection: $angleFilter) {
                ForEach(ProgressAngleFilter.allCases) { filter in
                    Text(filter.title).tag(filter)
                }
            }
            .pickerStyle(.segmented)
            .accessibilityHint("Filter progress sessions to compare the same camera angle")
        }
    }

    private var filteredEmptyCard: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("Not enough matching clips yet")
                .font(ServeAITheme.body(.headline, size: 16, weight: .semibold))
                .foregroundStyle(ServeAITheme.ink)
            Text("Complete at least two serves with a measurable \(selectedMetric.title.lowercased()) score from \(angleFilter.title.lowercased()) to plot a trend. Unobservable phases are omitted rather than guessed.")
                .font(ServeAITheme.body(.subheadline, size: 13))
                .foregroundStyle(ServeAITheme.mutedInk)
                .lineSpacing(3)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .serveAISurface()
    }

    private var trendHero: some View {
        HStack(alignment: .bottom) {
            VStack(alignment: .leading, spacing: 6) {
                ServeAISectionLabel(
                    text: selectedMetric == .overall
                        ? "Change since first serve"
                        : "\(selectedMetric.title) change"
                )
                HStack(alignment: .firstTextBaseline, spacing: 8) {
                    Text(change >= 0 ? "+\(change)" : "\(change)")
                        .font(ServeAITheme.display(.largeTitle, size: 52))
                        .foregroundStyle(change >= 0 ? ServeAITheme.brand : ServeAITheme.pink)
                        .contentTransition(.numericText())
                    Text("points")
                        .font(ServeAITheme.mono(.caption, size: 11, bold: true))
                        .tracking(0.8)
                        .foregroundStyle(ServeAITheme.mutedInk)
                }
                Text("\(points.count) matching serves · Practice signal, not an objective measure.")
                    .font(ServeAITheme.body(.caption, size: 12))
                    .foregroundStyle(ServeAITheme.mutedInk)
            }
            Spacer()
            Image(systemName: change >= 0 ? "arrow.up.right" : "arrow.down.right")
                .font(.system(size: 30, weight: .bold))
                .foregroundStyle(change >= 0 ? ServeAITheme.brand : ServeAITheme.pink)
        }
        .padding(.vertical, 22)
        .overlay(alignment: .bottom) { Rectangle().fill(ServeAITheme.separator).frame(height: 1) }
    }

    private var chartYMin: Int {
        max(0, (points.map(\.score).min() ?? 40) - 10)
    }

    private var chart: some View {
        Chart(points) { point in
            AreaMark(
                x: .value("Date", point.date),
                yStart: .value("Baseline", chartYMin),
                yEnd: .value("Score", point.score)
            )
            .foregroundStyle(
                LinearGradient(colors: [ServeAITheme.brand.opacity(0.24), ServeAITheme.brand.opacity(0.01)], startPoint: .top, endPoint: .bottom)
            )
            .interpolationMethod(.catmullRom)
            LineMark(
                x: .value("Date", point.date),
                y: .value("Score", point.score)
            )
            .foregroundStyle(ServeAITheme.brand)
            .lineStyle(StrokeStyle(lineWidth: 3, lineCap: .round))
            .interpolationMethod(.catmullRom)
            PointMark(
                x: .value("Date", point.date),
                y: .value("Score", point.score)
            )
            .foregroundStyle(ServeAITheme.ink)
            .symbolSize(62)
        }
        .chartYScale(domain: chartYMin...100)
        .chartYAxis {
            AxisMarks(position: .leading) { _ in
                AxisGridLine(stroke: StrokeStyle(lineWidth: 0.5)).foregroundStyle(ServeAITheme.separator)
                AxisValueLabel().foregroundStyle(ServeAITheme.mutedInk)
            }
        }
        .chartXAxis {
            AxisMarks(values: .automatic(desiredCount: 4)) { _ in
                AxisValueLabel(format: .dateTime.month(.abbreviated).day()).foregroundStyle(ServeAITheme.mutedInk)
            }
        }
        .frame(height: 260)
        .padding(.vertical, 16)
        .padding(.trailing, 10)
        .accessibilityLabel("\(selectedMetric.title) serve trend. \(change >= 0 ? "Up" : "Down") \(abs(change)) points across \(points.count) serves.")
    }

    private var recentScores: some View {
        let recent = Array(points.suffix(4).reversed())
        return VStack(alignment: .leading, spacing: 10) {
            ServeAISectionLabel(text: selectedMetric == .overall ? "Recent reads" : "Recent \(selectedMetric.title.lowercased()) reads")
            ForEach(recent) { point in
                HStack {
                    Text(point.date, format: .dateTime.month(.abbreviated).day())
                        .font(ServeAITheme.mono(.caption, size: 10))
                        .foregroundStyle(ServeAITheme.mutedInk)
                    Spacer()
                    Text(point.cameraAngle.title.uppercased())
                        .font(ServeAITheme.mono(.caption2, size: 9))
                        .foregroundStyle(ServeAITheme.faintInk)
                    Text(point.score, format: .number)
                        .font(ServeAITheme.display(.title3, size: 20))
                        .foregroundStyle(ServeAITheme.brand)
                        .frame(width: 42, alignment: .trailing)
                }
                .frame(minHeight: 44)
                if point.id != recent.last?.id { Divider().overlay(ServeAITheme.separator) }
            }
        }
        .serveAISurface()
    }

    private var comparisonGuide: some View {
        VStack(alignment: .leading, spacing: 12) {
            ServeAISectionLabel(text: "Compare like with like")
            Label("Filter by Side or Rear view for consistent comparisons", systemImage: "camera.viewfinder")
            Label("Keep distance and framing similar", systemImage: "arrow.left.and.right")
            Label("Compare videos with similar lighting", systemImage: "sun.max")
        }
        .font(ServeAITheme.body(.subheadline, size: 14))
        .foregroundStyle(ServeAITheme.ink)
        .frame(maxWidth: .infinity, alignment: .leading)
        .serveAISurface()
    }
}

#Preview { NavigationStack { ProgressViewScreen(analyses: MockData.history) } }
