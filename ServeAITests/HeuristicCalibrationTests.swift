import Foundation
import XCTest
@testable import ServeAI

final class HeuristicCalibrationTests: XCTestCase {
    func testSingleExtremeKneeFrameDoesNotCreateLoadingBreakdown() {
        let frames = [51, 108, 110, 112, 114].enumerated().map { index, angle in
            frame(time: Double(index), kneeInteriorAngle: Double(angle), shoulderLineAngle: 30)
        }
        let scores = HeuristicPhaseScorer().score(
            frames: frames,
            phases: [phase(.loading, 0, 4)],
            cameraAngle: .rear
        )
        let loading = scores.first { $0.phase == .loading }

        XCTAssertEqual(loading?.score, 90)
        XCTAssertTrue(loading?.note.contains("isolated extreme frames were excluded") == true)
    }

    func testOnlyImplausibleKneeFramesAreReportedUnavailable() {
        let frames = (0..<5).map {
            frame(time: Double($0), kneeInteriorAngle: 51, shoulderLineAngle: 30)
        }
        let scores = HeuristicPhaseScorer().score(
            frames: frames,
            phases: [phase(.loading, 0, 4)],
            cameraAngle: .rear
        )

        XCTAssertNil(scores.first { $0.phase == .loading }?.score)
    }

    func testReversedRearShoulderLineUsesAcuteImagePlaneTilt() {
        let frames = (0..<5).map {
            frame(time: Double($0), kneeInteriorAngle: 110, shoulderLineAngle: 107)
        }
        let scores = HeuristicPhaseScorer().score(
            frames: frames,
            phases: [phase(.trophyPosition, 0, 4)],
            cameraAngle: .rear
        )
        let trophy = scores.first { $0.phase == .trophyPosition }

        XCTAssertEqual(trophy?.score, 88)
        XCTAssertTrue(trophy?.note.contains("73°") == true)
    }

    func testSideViewShoulderTiltIsNotPresentedAs3DTechniqueGrade() {
        let frames = (0..<5).map {
            frame(time: Double($0), kneeInteriorAngle: 110, shoulderLineAngle: 35)
        }
        let scores = HeuristicPhaseScorer().score(
            frames: frames,
            phases: [phase(.trophyPosition, 0, 4)],
            cameraAngle: .side
        )

        XCTAssertNil(scores.first { $0.phase == .trophyPosition }?.score)
    }

    func testContactExtensionPrefersAthleticBendOverLockedOrCrampedElbow() throws {
        func contactScore(elbowInteriorDegrees: Double) -> Int? {
            let radians = elbowInteriorDegrees * .pi / 180
            let frames = (0..<5).map { index -> PoseFrame in
                let shoulder = PosePoint(x: 0.56, y: 0.65, confidence: 0.9)
                let elbow = PosePoint(x: 0.56, y: 0.78, confidence: 0.9)
                // Vector elbow->shoulder is (0, -0.13); rotate by elbowInteriorDegrees for wrist.
                let wrist = PosePoint(
                    x: elbow.x + sin(radians) * 0.13,
                    y: elbow.y - cos(radians) * 0.13,
                    confidence: 0.9
                )
                return PoseFrame(
                    timestamp: Double(index) * 0.05,
                    joints: [
                        .neck: PosePoint(x: 0.50, y: 0.72, confidence: 0.9),
                        .root: PosePoint(x: 0.50, y: 0.48, confidence: 0.9),
                        .leftShoulder: PosePoint(x: 0.44, y: 0.65, confidence: 0.9),
                        .leftElbow: PosePoint(x: 0.42, y: 0.55, confidence: 0.9),
                        .leftWrist: PosePoint(x: 0.43, y: 0.46, confidence: 0.9),
                        .rightShoulder: shoulder,
                        .rightElbow: elbow,
                        .rightWrist: wrist
                    ],
                    bodyConfidence: 0.9
                )
            }
            let scores = HeuristicPhaseScorer().score(
                frames: frames,
                phases: [phase(.contactPosition, 0, 0.20)],
                cameraAngle: .rear
            )
            return scores.first { $0.phase == .contactPosition }?.score
        }

        let athletic = try XCTUnwrap(contactScore(elbowInteriorDegrees: 158))
        let locked = try XCTUnwrap(contactScore(elbowInteriorDegrees: 179))
        let cramped = try XCTUnwrap(contactScore(elbowInteriorDegrees: 115))

        XCTAssertGreaterThan(athletic, locked)
        XCTAssertGreaterThan(athletic, cramped)
    }

    func testBeginnerLoadingToleranceDoesNotOverPenalizeModestKneeBend() throws {
        // 34 degrees of anatomical knee flexion = 146 degree interior angle.
        let frames = (0..<5).map {
            frame(time: Double($0), kneeInteriorAngle: 146, shoulderLineAngle: 30)
        }
        let beginner = try XCTUnwrap(
            HeuristicPhaseScorer()
                .score(frames: frames, phases: [phase(.loading, 0, 4)], cameraAngle: .side, skillLevel: .beginner)
                .first { $0.phase == .loading }?.score
        )
        let advanced = try XCTUnwrap(
            HeuristicPhaseScorer()
                .score(frames: frames, phases: [phase(.loading, 0, 4)], cameraAngle: .side, skillLevel: .advanced)
                .first { $0.phase == .loading }?.score
        )

        XCTAssertEqual(beginner, 90)
        XCTAssertLessThan(advanced, beginner)
    }

    private func frame(
        time: TimeInterval,
        kneeInteriorAngle: Double,
        shoulderLineAngle: Double
    ) -> PoseFrame {
        let kneeRadians = kneeInteriorAngle * .pi / 180
        let shoulderRadians = shoulderLineAngle * .pi / 180
        let knee = PosePoint(x: 0.50, y: 0.40, confidence: 0.9)
        let ankle = PosePoint(
            x: 0.50 + sin(kneeRadians) * 0.20,
            y: 0.40 + cos(kneeRadians) * 0.20,
            confidence: 0.9
        )
        let leftShoulder = PosePoint(x: 0.50, y: 0.65, confidence: 0.9)
        let rightShoulder = PosePoint(
            x: 0.50 + cos(shoulderRadians) * 0.18,
            y: 0.65 + sin(shoulderRadians) * 0.18,
            confidence: 0.9
        )
        return PoseFrame(
            timestamp: time,
            joints: [
                .root: PosePoint(x: 0.5, y: 0.48, confidence: 0.9),
                .leftHip: PosePoint(x: 0.50, y: 0.60, confidence: 0.9),
                .leftKnee: knee,
                .leftAnkle: ankle,
                .leftShoulder: leftShoulder,
                .rightShoulder: rightShoulder
            ],
            bodyConfidence: 0.9
        )
    }

    private func phase(
        _ phase: ServePhaseKind,
        _ start: TimeInterval,
        _ end: TimeInterval
    ) -> DetectedServePhase {
        DetectedServePhase(
            phase: phase,
            startTime: start,
            endTime: end,
            confidence: 0.9
        )
    }
}
