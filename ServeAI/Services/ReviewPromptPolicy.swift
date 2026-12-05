import Foundation

enum ReviewPromptPolicy {
    static let minimumCompletedRealAnalyses = 2

    static func completedRealAnalysesCount(in analyses: [ServeAnalysis]) -> Int {
        analyses.filter { analysis in
            analysis.source != .simulated && analysis.source != .researchCapture
        }.count
    }

    static func shouldRequestReview(
        completedRealAnalysesCount: Int,
        lastPromptedVersion: String,
        currentVersion: String
    ) -> Bool {
        let normalizedCurrent = currentVersion.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !normalizedCurrent.isEmpty else { return false }
        guard completedRealAnalysesCount >= minimumCompletedRealAnalyses else { return false }
        return lastPromptedVersion != normalizedCurrent
    }

    static var currentMarketingVersion: String {
        (Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String) ?? ""
    }
}
