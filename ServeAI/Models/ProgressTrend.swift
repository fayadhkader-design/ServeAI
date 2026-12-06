import Foundation

enum ProgressTrendMetric: String, CaseIterable, Identifiable, Hashable, Sendable {
    case overall
    case ballToss
    case loading
    case legDrive
    case contact
    case followThrough

    var id: String { rawValue }

    var title: String {
        switch self {
        case .overall: "Overall"
        case .ballToss: "Ball toss"
        case .loading: "Loading"
        case .legDrive: "Leg drive"
        case .contact: "Contact"
        case .followThrough: "Follow-through"
        }
    }

    var phaseKind: ServePhaseKind? {
        switch self {
        case .overall: nil
        case .ballToss: .ballToss
        case .loading: .loading
        case .legDrive: .legDrive
        case .contact: .contactPosition
        case .followThrough: .landingFollowThrough
        }
    }
}

enum ProgressAngleFilter: String, CaseIterable, Identifiable, Hashable, Sendable {
    case all
    case side
    case rear

    var id: String { rawValue }

    var title: String {
        switch self {
        case .all: "All views"
        case .side: "Side view"
        case .rear: "Rear view"
        }
    }

    func matches(_ angle: CameraAngle) -> Bool {
        switch self {
        case .all: true
        case .side: angle == .side
        case .rear: angle == .rear
        }
    }
}

struct ProgressTrendPoint: Identifiable, Hashable, Sendable {
    let id: UUID
    let date: Date
    let score: Int
    let cameraAngle: CameraAngle
}

enum ProgressTrendCalculator {
    static func points(
        from analyses: [ServeAnalysis],
        metric: ProgressTrendMetric,
        angleFilter: ProgressAngleFilter
    ) -> [ProgressTrendPoint] {
        analyses
            .filter { $0.source != .researchCapture && angleFilter.matches($0.cameraAngle) }
            .sorted { $0.createdAt < $1.createdAt }
            .compactMap { analysis in
                guard let value = value(for: metric, in: analysis) else { return nil }
                return ProgressTrendPoint(
                    id: analysis.id,
                    date: analysis.createdAt,
                    score: value,
                    cameraAngle: analysis.cameraAngle
                )
            }
    }

    static func delta(in points: [ProgressTrendPoint]) -> Int {
        guard let first = points.first, let last = points.last else { return 0 }
        return last.score - first.score
    }

    private static func value(for metric: ProgressTrendMetric, in analysis: ServeAnalysis) -> Int? {
        guard let phaseKind = metric.phaseKind else {
            return analysis.overallScore
        }
        return analysis.phaseScores.first(where: { $0.phase == phaseKind })?.score
    }
}
