import Foundation

protocol ServeFeedbackGenerating: Sendable {
    func generate(
        from phases: [PhaseScore],
        metrics: [TechnicalMetric],
        skillLevel: SkillLevel,
        preferredPriority: CoachTechniqueLabel?
    ) -> [CoachingInsight]
    func selectDrills(for insights: [CoachingInsight], skillLevel: SkillLevel) -> [RecommendedDrill]
}

extension ServeFeedbackGenerating {
    func generate(
        from phases: [PhaseScore],
        metrics: [TechnicalMetric],
        skillLevel: SkillLevel
    ) -> [CoachingInsight] {
        generate(from: phases, metrics: metrics, skillLevel: skillLevel, preferredPriority: nil)
    }
}

struct ServeFeedbackGenerator: ServeFeedbackGenerating {
    private static let kineticChainOrder: [ServePhaseKind] = [
        .ballToss,
        .startingStance,
        .loading,
        .trophyPosition,
        .legDrive,
        .contactPosition,
        .upwardAcceleration,
        .landingFollowThrough,
        .racketDrop,
        .pronation
    ]

    private static let armProxyPhases: Set<ServePhaseKind> = [.racketDrop, .pronation]

    func generate(
        from phases: [PhaseScore],
        metrics _: [TechnicalMetric],
        skillLevel: SkillLevel,
        preferredPriority: CoachTechniqueLabel?
    ) -> [CoachingInsight] {
        let measurable = phases.filter { $0.score != nil }
        let coachingEligible = measurable.filter { $0.confidence != .low }
        let observableEligible = coachingEligible.filter { !Self.armProxyPhases.contains($0.phase) }
        let strengthPool = observableEligible.isEmpty ? coachingEligible : observableEligible
        let strongest = strengthPool.max { ($0.score ?? 0) < ($1.score ?? 0) }
        var insights: [CoachingInsight] = []

        if let strongest {
            insights.append(CoachingInsight(
                title: "\(strongest.phase.shortTitle) is a stable base",
                category: strongest.phase.title,
                severity: .strength,
                observation: strongest.note,
                whyItMatters: "A repeatable phase gives the rest of the motion a reliable reference point.",
                correction: strengthCue(for: skillLevel),
                confidence: strongest.confidence,
                relatedPhase: strongest.phase
            ))
        }

        let modelRanked = preferredPriority
            .flatMap(priorityPhase)
            .flatMap { phase in coachingEligible.first(where: { $0.phase == phase }) }
        if let priority = modelRanked ?? selectKineticPriority(from: coachingEligible) {
            insights.append(priorityInsight(for: priority, skillLevel: skillLevel))
        }

        return Array(insights.prefix(4))
    }

    func selectDrills(for insights: [CoachingInsight], skillLevel: SkillLevel) -> [RecommendedDrill] {
        let maxRank = difficultyRank(skillLevel)
        let allowed = DrillLibrary.all.filter { difficultyRank($0.difficulty) <= maxRank }
        var selected: [RecommendedDrill] = []

        func appendIfNew(_ drill: RecommendedDrill) {
            guard selected.count < 3, !selected.contains(where: { $0.id == drill.id }) else { return }
            selected.append(drill)
        }

        for id in insights.compactMap(\.recommendedDrillID) {
            if let drill = allowed.first(where: { $0.id == id }) ?? DrillLibrary.drill(id: id),
               difficultyRank(drill.difficulty) <= maxRank {
                appendIfNew(drill)
            }
        }

        if let priorityPhase = insights.first(where: { $0.severity == .priority })?.relatedPhase {
            let related = allowed
                .filter { $0.relatedPhases.contains(priorityPhase) }
                .sorted { difficultyRank($0.difficulty) > difficultyRank($1.difficulty) }
            for drill in related {
                appendIfNew(drill)
            }
        }

        if selected.isEmpty {
            for drill in allowed.prefix(3) {
                appendIfNew(drill)
            }
        }
        return Array(selected.prefix(3))
    }

    private func selectKineticPriority(from eligible: [PhaseScore]) -> PhaseScore? {
        guard !eligible.isEmpty else { return nil }
        let observable = eligible.filter { !Self.armProxyPhases.contains($0.phase) }
        let pool: [PhaseScore]
        if let weakestObservable = observable.min(by: { ($0.score ?? 100) < ($1.score ?? 100) }),
           (weakestObservable.score ?? 100) < 82 {
            // Prefer directly observable body-pose faults over indirect wrist/forearm proxies.
            pool = observable
        } else {
            pool = eligible
        }

        guard let weakest = pool.min(by: { ($0.score ?? 100) < ($1.score ?? 100) }),
              let weakestScore = weakest.score else {
            return nil
        }

        // Fix the earliest genuine upstream fault (< 75) in the kinetic chain unless a downstream fault is >= 10 points worse.
        let upstreamFaults = pool.filter { candidate in
            guard let score = candidate.score else { return false }
            return score < 75 && score <= weakestScore + 10
        }
        if let earliestFault = upstreamFaults.min(by: { chainRank($0.phase) < chainRank($1.phase) }) {
            return earliestFault
        }
        return weakest
    }

    private func chainRank(_ phase: ServePhaseKind) -> Int {
        Self.kineticChainOrder.firstIndex(of: phase) ?? Self.kineticChainOrder.count
    }

    private func difficultyRank(_ level: SkillLevel) -> Int {
        switch level {
        case .beginner: 0
        case .intermediate: 1
        case .advanced: 2
        case .competitive: 3
        }
    }

    private func strengthCue(for level: SkillLevel) -> String {
        switch level {
        case .beginner:
            "Keep this part of your motion relaxed and repeatable while focusing on the one priority below."
        case .intermediate:
            "Keep this cue unchanged while linking it into the priority below."
        case .advanced, .competitive:
            "Preserve this baseline under pace while refining the priority below."
        }
    }

    private func priorityInsight(for score: PhaseScore, skillLevel: SkillLevel) -> CoachingInsight {
        switch score.phase {
        case .ballToss:
            let drillID: String = switch skillLevel {
            case .beginner: "toss-catch"
            case .intermediate, .advanced: "toss-target"
            case .competitive: "tempo-rhythm-serves"
            }
            let correction: String = switch skillLevel {
            case .beginner:
                "Lift the ball with a relaxed, straight arm instead of flicking the wrist, and leave the tossing hand pointing up. Judge ball placement separately because this analysis does not track the ball."
            case .intermediate:
                "Rehearse the toss without swinging: keep the elbow comfortably extended and hold the tossing arm tall into trophy position. Judge actual ball placement separately, because this analysis does not track the ball."
            case .advanced, .competitive:
                "Keep the toss-arm tempo identical across first and second serves and hold the front arm upright until the legs begin to drive. Ball placement must be judged separately."
            }
            return CoachingInsight(title: "Finish the toss-arm path", category: "Ball toss", severity: .priority, observation: score.note, whyItMatters: "A calm, extended toss-arm path sets the timing for loading, trophy alignment, and contact height.", correction: correction, recommendedDrillID: drillID, confidence: score.confidence, relatedPhase: .ballToss)

        case .loading:
            let drillID: String = skillLevel == .beginner ? "trophy-freeze" : "knee-drive"
            let correction: String = switch skillLevel {
            case .beginner:
                "Add a comfortable, balanced knee bend as the tossing hand rises, without rushing straight into the swing."
            case .intermediate:
                "Bend smoothly through both knees as you reach trophy position, pause briefly in practice to feel balance, then drive upward."
            case .advanced, .competitive:
                "Load into a deeper, athletic knee bend timed directly with the toss peak so elastic energy transfers smoothly into vertical leg drive."
            }
            return CoachingInsight(title: "Load the legs before swinging", category: "Loading", severity: .priority, observation: score.note, whyItMatters: "A balanced knee load creates upward power and reduces stress on the shoulder and elbow.", correction: correction, recommendedDrillID: drillID, confidence: score.confidence, relatedPhase: .loading)

        case .trophyPosition:
            let drillID: String = skillLevel == .beginner ? "elbow-slot-check" : "trophy-freeze"
            let correction: String = switch skillLevel {
            case .beginner:
                "Pause in trophy position in practice with your front hand high and your hitting elbow near shoulder level."
            case .intermediate:
                "Hold trophy position for a beat in practice: keep the front shoulder higher than the back shoulder and avoid letting the hitting elbow drop."
            case .advanced, .competitive:
                "Preserve shoulder tilt and front-arm height through the end of loading so the trunk uncoils cleanly instead of opening early."
            }
            return CoachingInsight(title: "Organize the trophy position", category: "Trophy position", severity: .priority, observation: score.note, whyItMatters: "Clear shoulder tilt and elbow height set up an effortless upward swing path.", correction: correction, recommendedDrillID: drillID, confidence: score.confidence, relatedPhase: .trophyPosition)

        case .legDrive:
            let drillID: String = switch skillLevel {
            case .beginner: "half-serve"
            case .intermediate: "knee-drive"
            case .advanced, .competitive: "explode-and-stick"
            }
            let correction: String = switch skillLevel {
            case .beginner:
                "Push up gently through your legs before reaching tall with the hitting arm."
            case .intermediate:
                "Drive upward through the knees as the tossing arm tucks in, letting the legs start the upward reach."
            case .advanced, .competitive:
                "Sequence full knee extension and vertical body rise ahead of the hitting wrist peak so lower-body momentum drives into contact."
            }
            return CoachingInsight(title: "Drive upward through the legs", category: "Leg drive", severity: .priority, observation: score.note, whyItMatters: "Sequential leg drive elevates contact height and powers the kinetic chain.", correction: correction, recommendedDrillID: drillID, confidence: score.confidence, relatedPhase: .legDrive)

        case .contactPosition, .upwardAcceleration:
            let drillID: String = switch skillLevel {
            case .beginner, .intermediate: "contact-height"
            case .advanced: "explode-and-stick"
            case .competitive: "tempo-rhythm-serves"
            }
            let correction: String = switch skillLevel {
            case .beginner:
                "Keep your eyes up and reach tall like a high-five instead of bending the hitting elbow early."
            case .intermediate:
                "Keep your head up and extend the hitting arm comfortably (just short of locked) before letting the follow-through pull it down."
            case .advanced, .competitive:
                "Maintain head posture and hit at comfortable full reach (~150°–165° elbow extension) so the arm whips upward without cramping."
            }
            return CoachingInsight(title: "Reach taller through contact", category: "Contact", severity: .priority, observation: score.note, whyItMatters: "A tall, comfortable extension raises the contact window and creates a cleaner margin over the net.", correction: correction, recommendedDrillID: drillID, confidence: score.confidence, relatedPhase: score.phase)

        case .racketDrop:
            let drillID: String = skillLevel == .beginner ? "elbow-slot-check" : "racket-drop-sock"
            return CoachingInsight(title: "Keep the hitting arm loose", category: "Racket preparation", severity: .priority, observation: score.note, whyItMatters: "A continuous, relaxed arm loop preserves acceleration into contact.", correction: "Rehearse a slow, continuous serve loop with a loose grip and avoid forcing the racket behind the back.", recommendedDrillID: drillID, confidence: score.confidence, relatedPhase: score.phase)

        case .pronation:
            let drillID: String = skillLevel == .beginner ? "shadow-serve" : "pronation-shadow"
            return CoachingInsight(title: "Allow rotation after extension", category: "Arm action", severity: .priority, observation: score.note, whyItMatters: "A relaxed post-contact turn supports a continuous follow-through without forcing a wrist snap.", correction: "Shadow the swing slowly with the racket edge leading upward, then let the strings turn outward naturally after imagined contact.", recommendedDrillID: drillID, confidence: score.confidence, relatedPhase: score.phase)

        case .landingFollowThrough:
            let drillID: String = switch skillLevel {
            case .beginner: "hold-balance"
            case .intermediate, .advanced: "forward-landing-line"
            case .competitive: "pressure-landing-recovery"
            }
            let correction: String = switch skillLevel {
            case .beginner:
                "Serve at comfortable pace and hold your landing balanced for three seconds with your chest facing the court."
            case .intermediate, .advanced:
                "Land softly on the front leg inside the baseline with a slight landing-knee flex before recovering."
            case .competitive:
                "Absorb forward momentum cleanly through the front knee and flow straight into a balanced split-step recovery."
            }
            return CoachingInsight(title: "Finish balanced into the court", category: "Follow-through", severity: .priority, observation: score.note, whyItMatters: "A controlled landing shows momentum traveled toward the target instead of leaking sideways or backward.", correction: correction, recommendedDrillID: drillID, confidence: score.confidence, relatedPhase: .landingFollowThrough)

        case .startingStance:
            return CoachingInsight(title: "Build a calmer starting shape", category: score.phase.title, severity: .priority, observation: score.note, whyItMatters: "A balanced setup over your base of support reduces compensations later in the serve.", correction: "Rehearse the setup slowly with your weight centered over your feet before starting the toss.", recommendedDrillID: "shadow-serve", confidence: score.confidence, relatedPhase: score.phase)
        }
    }

    private func priorityPhase(for label: CoachTechniqueLabel) -> ServePhaseKind? {
        switch label {
        case .loadingSequence: .loading
        case .legDriveTiming: .legDrive
        case .contactReach: .contactPosition
        case .landingBalance: .landingFollowThrough
        case .tossPlacement: .ballToss
        case .trophyAlignment: .trophyPosition
        }
    }
}
