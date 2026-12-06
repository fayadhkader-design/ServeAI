import Foundation
import XCTest
@testable import ServeAI

final class ReleaseV102Tests: XCTestCase {
    private let metadata = VideoMetadata(
        duration: 6.0,
        width: 1920,
        height: 1080,
        nominalFrameRate: 60,
        usableFrames: 10,
        sampledFrames: 10
    )

    func testTopReachClippingProducesSpecificOverheadAdvisory() {
        var frames = (0..<10).map { centeredFrame(timestamp: Double($0) / 3) }
        var contactJoints = frames[5].joints
        contactJoints[.rightWrist] = PosePoint(x: 0.52, y: 0.985, confidence: 0.90)
        frames[5] = PoseFrame(timestamp: frames[5].timestamp, joints: contactJoints, bodyConfidence: 0.92)

        let report = RecordingQualityEvaluator().evaluate(metadata: metadata, poseFrames: frames)

        let edgeIssue = report.issues.first { $0.kind == .edgeClipping }
        XCTAssertNotNil(edgeIssue)
        XCTAssertEqual(edgeIssue?.severity, .advisory)
        XCTAssertTrue(edgeIssue?.title.lowercased().contains("top") == true)
        XCTAssertTrue(edgeIssue?.recovery.lowercased().contains("headroom") == true)
    }

    func testBottomEdgeClippingNamesFeetCutoff() {
        let frames = (0..<10).map { index -> PoseFrame in
            var joints = centeredFrame(timestamp: Double(index) / 3).joints
            joints[.leftAnkle] = PosePoint(x: 0.45, y: 0.015, confidence: 0.90)
            joints[.rightAnkle] = PosePoint(x: 0.55, y: 0.015, confidence: 0.90)
            return PoseFrame(timestamp: Double(index) / 3, joints: joints, bodyConfidence: 0.92)
        }

        let report = RecordingQualityEvaluator().evaluate(metadata: metadata, poseFrames: frames)

        let edgeIssue = report.issues.first { $0.kind == .edgeClipping }
        XCTAssertNotNil(edgeIssue)
        XCTAssertEqual(edgeIssue?.severity, .blocking)
        XCTAssertTrue(edgeIssue?.title.lowercased().contains("bottom") == true || edgeIssue?.title.lowercased().contains("feet") == true)
    }

    func testMissingHandsNamesOverheadVisibilityIssue() {
        let frames = (0..<10).map { index -> PoseFrame in
            var joints = centeredFrame(timestamp: Double(index) / 3).joints
            joints.removeValue(forKey: .rightWrist)
            return PoseFrame(timestamp: Double(index) / 3, joints: joints, bodyConfidence: 0.85)
        }

        let report = RecordingQualityEvaluator().evaluate(metadata: metadata, poseFrames: frames)

        let visibilityIssue = report.issues.first { $0.kind == .fullBodyVisibility }
        XCTAssertNotNil(visibilityIssue)
        XCTAssertEqual(visibilityIssue?.severity, .blocking)
        XCTAssertTrue(visibilityIssue?.title.lowercased().contains("hands") == true)
    }

    func testProgressTrendCalculatorFiltersByPhaseAndAngleAndDropsNilPhases() {
        let day1 = Date(timeIntervalSince1970: 1_700_000_000)
        let day2 = day1.addingTimeInterval(86_400 * 4)
        let day3 = day1.addingTimeInterval(86_400 * 9)

        let sideOld = makeAnalysis(date: day1, angle: .side, overall: 68, ballToss: 58, loading: 70)
        let rearMid = makeAnalysis(date: day2, angle: .rear, overall: 74, ballToss: nil, loading: 76)
        let sideNew = makeAnalysis(date: day3, angle: .side, overall: 78, ballToss: 71, loading: 80)

        let allToss = ProgressTrendCalculator.points(from: [sideNew, rearMid, sideOld], metric: .ballToss, angleFilter: .all)
        XCTAssertEqual(allToss.map(\.score), [58, 71])
        XCTAssertEqual(ProgressTrendCalculator.delta(in: allToss), 13)

        let rearLoading = ProgressTrendCalculator.points(from: [sideOld, rearMid, sideNew], metric: .loading, angleFilter: .rear)
        XCTAssertEqual(rearLoading.map(\.score), [76])

        let sideOverall = ProgressTrendCalculator.points(from: [sideOld, rearMid, sideNew], metric: .overall, angleFilter: .side)
        XCTAssertEqual(sideOverall.map(\.score), [68, 78])
        XCTAssertEqual(ProgressTrendCalculator.delta(in: sideOverall), 10)
    }

    private func centeredFrame(timestamp: TimeInterval) -> PoseFrame {
        let joints = Dictionary(uniqueKeysWithValues: BodyJoint.allCases.map { joint in
            let idx = Double(BodyJoint.allCases.firstIndex(of: joint) ?? 0)
            return (joint, PosePoint(x: 0.35 + idx * 0.018, y: 0.20 + idx * 0.032, confidence: 0.92))
        })
        return PoseFrame(timestamp: timestamp, joints: joints, bodyConfidence: 0.92)
    }

    private func makeAnalysis(
        date: Date,
        angle: CameraAngle,
        overall: Int,
        ballToss: Int?,
        loading: Int?
    ) -> ServeAnalysis {
        let base = MockData.analysis(cameraAngle: angle, date: date)
        let phases = [
            PhaseScore(phase: .ballToss, score: ballToss, confidence: ballToss == nil ? .low : .medium, note: "Toss"),
            PhaseScore(phase: .loading, score: loading, confidence: loading == nil ? .low : .high, note: "Loading")
        ]
        return ServeAnalysis(
            createdAt: date,
            overallScore: overall,
            skillLevel: .intermediate,
            cameraAngle: angle,
            source: .vision,
            videoURL: nil,
            phaseScores: phases,
            technicalMetrics: base.technicalMetrics,
            insights: base.insights,
            drills: base.drills,
            limitations: base.limitations,
            confidence: base.confidence,
            videoMetadata: base.videoMetadata
        )
    }
}
