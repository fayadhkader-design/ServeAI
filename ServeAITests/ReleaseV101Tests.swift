import Foundation
import XCTest
@testable import ServeAI

final class ReleaseV101Tests: XCTestCase {
    func testPhaseScoreDecodesLegacyPayloadWithoutTimingFields() throws {
        let legacyJSON = """
        {
            "phase": \(ServePhaseKind.contactPosition.rawValue),
            "score": 82,
            "confidence": "medium",
            "note": "Arm extension looks solid."
        }
        """.data(using: .utf8)!

        let decoded = try JSONDecoder().decode(PhaseScore.self, from: legacyJSON)
        XCTAssertEqual(decoded.phase, .contactPosition)
        XCTAssertEqual(decoded.score, 82)
        XCTAssertNil(decoded.startTime)
        XCTAssertNil(decoded.endTime)
        XCTAssertNil(decoded.midpointTime)
    }

    func testPhaseScoreMidpointAndWithTiming() {
        let base = PhaseScore(phase: .ballToss, score: 74, confidence: .high, note: "Consistent release.")
        let timed = base.withTiming(startTime: 1.2, endTime: 2.0)

        XCTAssertEqual(timed.startTime ?? -1, 1.2, accuracy: 0.0001)
        XCTAssertEqual(timed.endTime ?? -1, 2.0, accuracy: 0.0001)
        XCTAssertEqual(timed.midpointTime ?? -1, 1.6, accuracy: 0.0001)
        XCTAssertEqual(timed.score, 74)
    }

    func testReviewPromptPolicyFiltersOutSimulatedAndResearchAnalyses() {
        let simulated = MockData.analysis()
        let realOne = ServeAnalysis(
            overallScore: 76,
            skillLevel: .intermediate,
            cameraAngle: .side,
            source: .vision,
            videoURL: nil,
            phaseScores: simulated.phaseScores,
            technicalMetrics: simulated.technicalMetrics,
            insights: simulated.insights,
            drills: simulated.drills,
            limitations: simulated.limitations,
            confidence: simulated.confidence,
            videoMetadata: simulated.videoMetadata
        )
        let research = ServeAnalysis(
            overallScore: 0,
            skillLevel: .intermediate,
            cameraAngle: .side,
            source: .researchCapture,
            videoURL: nil,
            phaseScores: [],
            technicalMetrics: [],
            insights: [],
            drills: [],
            limitations: [],
            confidence: simulated.confidence,
            videoMetadata: simulated.videoMetadata
        )

        XCTAssertEqual(ReviewPromptPolicy.completedRealAnalysesCount(in: [simulated, research, realOne]), 1)
        XCTAssertEqual(ReviewPromptPolicy.completedRealAnalysesCount(in: [simulated, research, realOne, realOne]), 2)
    }

    func testReviewPromptPolicyGatingRules() {
        XCTAssertFalse(ReviewPromptPolicy.shouldRequestReview(
            completedRealAnalysesCount: 1,
            lastPromptedVersion: "",
            currentVersion: "1.0.1"
        ))
        XCTAssertTrue(ReviewPromptPolicy.shouldRequestReview(
            completedRealAnalysesCount: 2,
            lastPromptedVersion: "",
            currentVersion: "1.0.1"
        ))
        XCTAssertFalse(ReviewPromptPolicy.shouldRequestReview(
            completedRealAnalysesCount: 5,
            lastPromptedVersion: "1.0.1",
            currentVersion: "1.0.1"
        ))
        XCTAssertTrue(ReviewPromptPolicy.shouldRequestReview(
            completedRealAnalysesCount: 3,
            lastPromptedVersion: "1.0.1",
            currentVersion: "1.1"
        ))
        XCTAssertFalse(ReviewPromptPolicy.shouldRequestReview(
            completedRealAnalysesCount: 3,
            lastPromptedVersion: "",
            currentVersion: "   "
        ))
    }

    func testServeScoreGradeBoundaries() {
        XCTAssertEqual(ServeScoreGrade.letter(for: 95), "A+")
        XCTAssertEqual(ServeScoreGrade.letter(for: 80), "B")
        XCTAssertEqual(ServeScoreGrade.letter(for: 74), "C+")
        XCTAssertEqual(ServeScoreGrade.letter(for: 55), "F")
    }

    @MainActor
    func testServeShareCardRendererProducesNonEmptyImage() {
        let image = ServeShareCardRenderer.renderImage(for: MockData.analysis(), scale: 2.0)
        XCTAssertNotNil(image)
        XCTAssertGreaterThan(image?.size.width ?? 0, 300)
        XCTAssertGreaterThan(image?.size.height ?? 0, 400)
    }
}
