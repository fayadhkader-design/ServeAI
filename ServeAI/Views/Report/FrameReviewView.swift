import AVKit
import SwiftUI

struct FrameReviewView: View {
    private enum PlaybackSpeed: Double, CaseIterable, Identifiable {
        case quarter = 0.25
        case half = 0.5
        case normal = 1.0

        var id: Double { rawValue }

        var label: String {
            switch self {
            case .quarter: "0.25×"
            case .half: "0.5×"
            case .normal: "1×"
            }
        }
    }

    @Environment(\.dismiss) private var dismiss
    let analysis: ServeAnalysis
    @State private var selectedIndex = 0
    @State private var player: AVPlayer?
    @State private var isPlaying = false
    @State private var playbackSpeed: PlaybackSpeed = .half
    @State private var currentTime: TimeInterval = 0
    @State private var timeObserver: Any?
    @State private var endObserver: NSObjectProtocol?

    private var phases: [PhaseScore] { analysis.phaseScores }
    private var selected: PhaseScore? {
        guard phases.indices.contains(selectedIndex) else { return nil }
        return phases[selectedIndex]
    }
    private var clipDuration: TimeInterval { max(analysis.videoMetadata.duration, 0.1) }
    private var frameStepSeconds: TimeInterval {
        let fps = analysis.videoMetadata.nominalFrameRate >= 15 ? analysis.videoMetadata.nominalFrameRate : 30
        return 1.0 / fps
    }

    var body: some View {
        ScrollView {
            VStack(spacing: 14) {
                header
                frameStage
                phaseNoteCard
                playbackControls
                speedAndStepBar
                phaseStrip
                navigationControls
            }
            .frame(maxWidth: 560)
            .padding(.top, 12)
            .padding(.bottom, 28)
        }
        .scrollIndicators(.hidden)
        .serveAIBackground()
        .toolbar(.hidden, for: .navigationBar)
        .onAppear { setupPlayer() }
        .onDisappear { tearDownPlayer() }
    }

    private var header: some View {
        HStack(spacing: 12) {
            Button { dismiss() } label: {
                Image(systemName: "arrow.left")
                    .frame(width: 44, height: 44)
                    .background(ServeAITheme.elevatedSurface, in: Circle())
            }
            .foregroundStyle(ServeAITheme.ink)
            .accessibilityLabel("Back to verdict")
            Text("Frame by frame")
                .font(ServeAITheme.display(.title3, size: 18))
            Spacer()
            Text(phaseTag)
                .font(ServeAITheme.display(.caption, size: 11))
                .foregroundStyle(ServeAITheme.background)
                .padding(.horizontal, 10)
                .padding(.vertical, 6)
                .background(phaseColor, in: Capsule())
        }
        .padding(.horizontal, 20)
    }

    private var frameStage: some View {
        ZStack(alignment: .topLeading) {
            RoundedRectangle(cornerRadius: 22, style: .continuous)
                .fill(ServeAITheme.deepSurface)
            if let player {
                VideoPlayer(player: player)
                    .clipShape(RoundedRectangle(cornerRadius: 22, style: .continuous))
                    .accessibilityLabel("Analyzed serve video")
            } else {
                VStack(spacing: 12) {
                    Image(systemName: "film")
                        .font(.system(size: 34, weight: .medium))
                    Text("Serve footage unavailable")
                        .font(ServeAITheme.mono(.caption, size: 10, bold: true))
                        .tracking(1)
                }
                .foregroundStyle(ServeAITheme.faintInk)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            }

            HStack {
                Text("\(formattedTime(currentTime)) · \(selected?.phase.shortTitle.uppercased() ?? "PHASE")")
                    .font(ServeAITheme.mono(.caption2, size: 9.5, bold: true))
                    .tracking(0.6)
                    .foregroundStyle(ServeAITheme.brand)
                    .padding(.horizontal, 10)
                    .padding(.vertical, 7)
                    .background(ServeAITheme.background.opacity(0.84), in: Capsule())
                Spacer()
                if let score = selected?.score {
                    Text("\(score)/100")
                        .font(ServeAITheme.mono(.caption2, size: 10, bold: true))
                        .foregroundStyle(ServeAITheme.ink)
                        .padding(.horizontal, 10)
                        .padding(.vertical, 7)
                        .background(ServeAITheme.background.opacity(0.84), in: Capsule())
                }
            }
            .padding(12)
            .allowsHitTesting(false)
        }
        .aspectRatio(3 / 4, contentMode: .fit)
        .overlay { RoundedRectangle(cornerRadius: 22, style: .continuous).stroke(ServeAITheme.separator) }
        .padding(.horizontal, 20)
    }

    private var phaseNoteCard: some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack {
                Text(selected?.phase.title ?? "Phase")
                    .font(ServeAITheme.body(.subheadline, size: 14, weight: .semibold))
                    .foregroundStyle(ServeAITheme.ink)
                Spacer()
                if let window = phaseWindowLabel {
                    Text(window)
                        .font(ServeAITheme.mono(.caption2, size: 10))
                        .foregroundStyle(ServeAITheme.mutedInk)
                }
            }
            Text(selected?.note ?? "No phase note is available.")
                .font(ServeAITheme.body(.caption, size: 13))
                .foregroundStyle(ServeAITheme.mutedInk)
                .lineSpacing(3)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(14)
        .background(ServeAITheme.surface, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
        .overlay { RoundedRectangle(cornerRadius: 14, style: .continuous).stroke(ServeAITheme.separator) }
        .padding(.horizontal, 20)
    }

    private var playbackControls: some View {
        HStack(spacing: 12) {
            Button {
                togglePlayback()
            } label: {
                Image(systemName: isPlaying ? "pause.fill" : "play.fill")
                    .foregroundStyle(ServeAITheme.background)
                    .frame(width: 44, height: 44)
                    .background(ServeAITheme.brand, in: Circle())
            }
            .disabled(player == nil)
            .accessibilityLabel(isPlaying ? "Pause video" : "Play video at \(playbackSpeed.label)")

            GeometryReader { geometry in
                ZStack(alignment: .leading) {
                    Capsule().fill(ServeAITheme.ink.opacity(0.12)).frame(height: 8)
                    Capsule().fill(ServeAITheme.brand)
                        .frame(width: max(8, geometry.size.width * timelineProgress), height: 8)
                    Circle()
                        .fill(ServeAITheme.ink)
                        .frame(width: 18, height: 18)
                        .offset(x: max(0, min(geometry.size.width - 18, geometry.size.width * timelineProgress - 9)))
                }
                .frame(maxHeight: .infinity)
            }
            .frame(height: 44)
            .accessibilityHidden(true)

            Text(formattedTime(currentTime))
                .font(ServeAITheme.mono(.caption2, size: 10))
                .foregroundStyle(ServeAITheme.mutedInk)
                .frame(minWidth: 36, alignment: .trailing)
        }
        .padding(.horizontal, 20)
    }

    private var speedAndStepBar: some View {
        HStack(spacing: 8) {
            HStack(spacing: 4) {
                ForEach(PlaybackSpeed.allCases) { speed in
                    Button {
                        playbackSpeed = speed
                        if isPlaying {
                            player?.rate = Float(speed.rawValue)
                        }
                    } label: {
                        Text(speed.label)
                            .font(ServeAITheme.mono(.caption2, size: 11, bold: true))
                            .foregroundStyle(playbackSpeed == speed ? ServeAITheme.onBrand : ServeAITheme.mutedInk)
                            .padding(.horizontal, 10)
                            .frame(minHeight: 36)
                            .background(
                                playbackSpeed == speed ? ServeAITheme.brand : ServeAITheme.surface,
                                in: RoundedRectangle(cornerRadius: 9, style: .continuous)
                            )
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("Playback speed \(speed.label)")
                    .accessibilityAddTraits(playbackSpeed == speed ? .isSelected : [])
                }
            }
            .padding(3)
            .background(ServeAITheme.surface, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
            .overlay { RoundedRectangle(cornerRadius: 12, style: .continuous).stroke(ServeAITheme.separator) }

            Spacer()

            HStack(spacing: 6) {
                Button { stepFrame(by: -1) } label: {
                    Label("-1f", systemImage: "backward.frame.fill")
                        .font(ServeAITheme.mono(.caption2, size: 11, bold: true))
                        .foregroundStyle(ServeAITheme.ink)
                        .padding(.horizontal, 10)
                        .frame(minHeight: 42)
                        .background(ServeAITheme.surface, in: RoundedRectangle(cornerRadius: 10, style: .continuous))
                        .overlay { RoundedRectangle(cornerRadius: 10, style: .continuous).stroke(ServeAITheme.separator) }
                }
                .buttonStyle(.plain)
                .disabled(player == nil)
                .accessibilityLabel("Step back one frame")

                Button { stepFrame(by: 1) } label: {
                    Label("+1f", systemImage: "forward.frame.fill")
                        .font(ServeAITheme.mono(.caption2, size: 11, bold: true))
                        .foregroundStyle(ServeAITheme.ink)
                        .padding(.horizontal, 10)
                        .frame(minHeight: 42)
                        .background(ServeAITheme.surface, in: RoundedRectangle(cornerRadius: 10, style: .continuous))
                        .overlay { RoundedRectangle(cornerRadius: 10, style: .continuous).stroke(ServeAITheme.separator) }
                }
                .buttonStyle(.plain)
                .disabled(player == nil)
                .accessibilityLabel("Step forward one frame")
            }
        }
        .padding(.horizontal, 20)
    }

    private var phaseStrip: some View {
        ScrollView(.horizontal) {
            HStack(spacing: 9) {
                ForEach(Array(phases.enumerated()), id: \.element.id) { index, phase in
                    Button {
                        select(index)
                    } label: {
                        VStack(spacing: 7) {
                            ZStack(alignment: .topTrailing) {
                                RoundedRectangle(cornerRadius: 14, style: .continuous)
                                    .fill(ServeAITheme.deepSurface)
                                    .frame(width: 82, height: 104)
                                    .overlay {
                                        RoundedRectangle(cornerRadius: 14, style: .continuous)
                                            .stroke(index == selectedIndex ? color(for: phase) : ServeAITheme.separator, lineWidth: index == selectedIndex ? 2 : 1)
                                    }
                                Image(systemName: phase.phase == .ballToss ? "arrow.up" : "figure.tennis")
                                    .font(.system(size: 25, weight: .light))
                                    .foregroundStyle(ServeAITheme.ink.opacity(index == selectedIndex ? 0.72 : 0.30))
                                    .frame(width: 82, height: 104)
                                Circle()
                                    .fill(color(for: phase))
                                    .frame(width: 8, height: 8)
                                    .padding(7)
                            }
                            Text(phase.phase.shortTitle.uppercased())
                                .font(ServeAITheme.display(.caption2, size: 9))
                                .foregroundStyle(index == selectedIndex ? color(for: phase) : ServeAITheme.faintInk)
                                .lineLimit(1)
                                .minimumScaleFactor(0.6)
                                .frame(width: 82)
                        }
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("\(phase.phase.title), \(phase.score.map { "\($0) out of 100" } ?? "insufficient visibility")")
                }
            }
            .padding(.horizontal, 20)
            .padding(.vertical, 4)
        }
        .scrollIndicators(.hidden)
    }

    private var navigationControls: some View {
        HStack(spacing: 9) {
            Button { select(max(0, selectedIndex - 1)) } label: {
                Label("Previous", systemImage: "arrow.left")
            }
            .buttonStyle(ServeAISecondaryButtonStyle())
            .disabled(selectedIndex == 0)

            Button { select(min(phases.count - 1, selectedIndex + 1)) } label: {
                HStack { Text("Next"); Image(systemName: "arrow.right") }
            }
            .font(ServeAITheme.display(.caption, size: 13))
            .foregroundStyle(ServeAITheme.brand)
            .frame(maxWidth: .infinity, minHeight: 52)
            .background(ServeAITheme.brand.opacity(0.14), in: RoundedRectangle(cornerRadius: 18, style: .continuous))
            .overlay { RoundedRectangle(cornerRadius: 18, style: .continuous).stroke(ServeAITheme.brand.opacity(0.36)) }
            .disabled(selectedIndex >= phases.count - 1)
        }
        .padding(.horizontal, 20)
    }

    private var timelineProgress: CGFloat {
        let ratio = currentTime / clipDuration
        return CGFloat(max(0, min(1, ratio)))
    }

    private var phaseWindowLabel: String? {
        guard let selected, let start = selected.startTime, let end = selected.endTime else { return nil }
        return "\(formattedTime(start))–\(formattedTime(end))"
    }

    private func formattedTime(_ seconds: TimeInterval) -> String {
        String(format: "%.2fs", max(0, seconds))
    }

    private var phaseColor: Color {
        selected.map(color(for:)) ?? ServeAITheme.faintInk
    }

    private var phaseTag: String {
        guard let score = selected?.score else { return "LIMITED" }
        if score >= 80 { return "GOOD" }
        if score >= 70 { return "WORK" }
        return "FIX"
    }

    private func color(for phase: PhaseScore) -> Color {
        guard let score = phase.score else { return ServeAITheme.faintInk }
        if score >= 80 { return ServeAITheme.brand }
        if score >= 70 { return ServeAITheme.cyan }
        if score >= 60 { return ServeAITheme.orange }
        return ServeAITheme.pink
    }

    private func targetTime(for index: Int) -> TimeInterval {
        guard phases.indices.contains(index) else { return 0 }
        if let midpoint = phases[index].midpointTime {
            return max(0, min(clipDuration, midpoint))
        }
        guard phases.count > 1 else { return 0 }
        return clipDuration * Double(index) / Double(phases.count - 1)
    }

    private func setupPlayer() {
        let initialTime = targetTime(for: selectedIndex)
        currentTime = initialTime
        guard let url = analysis.videoURL, FileManager.default.fileExists(atPath: url.path) else { return }
        let avPlayer = AVPlayer(url: url)
        player = avPlayer
        seekPrecisely(to: initialTime, in: avPlayer)

        timeObserver = avPlayer.addPeriodicTimeObserver(
            forInterval: CMTime(seconds: 0.04, preferredTimescale: 600),
            queue: .main
        ) { time in
            let seconds = time.seconds
            guard seconds.isFinite else { return }
            currentTime = seconds
            syncSelectedPhase(for: seconds)
        }

        endObserver = NotificationCenter.default.addObserver(
            forName: .AVPlayerItemDidPlayToEndTime,
            object: avPlayer.currentItem,
            queue: .main
        ) { _ in
            isPlaying = false
        }
    }

    private func tearDownPlayer() {
        player?.pause()
        isPlaying = false
        if let timeObserver, let player {
            player.removeTimeObserver(timeObserver)
        }
        timeObserver = nil
        if let endObserver {
            NotificationCenter.default.removeObserver(endObserver)
        }
        endObserver = nil
    }

    private func togglePlayback() {
        guard let player else { return }
        if isPlaying {
            player.pause()
            isPlaying = false
        } else {
            if currentTime >= clipDuration - 0.05 {
                seekPrecisely(to: 0, in: player)
            }
            player.play()
            player.rate = Float(playbackSpeed.rawValue)
            isPlaying = true
        }
    }

    private func stepFrame(by delta: Int) {
        guard let player else { return }
        player.pause()
        isPlaying = false
        let nextTime = max(0, min(clipDuration, currentTime + Double(delta) * frameStepSeconds))
        currentTime = nextTime
        seekPrecisely(to: nextTime, in: player)
        syncSelectedPhase(for: nextTime)
    }

    private func select(_ index: Int) {
        guard phases.indices.contains(index) else { return }
        selectedIndex = index
        isPlaying = false
        player?.pause()
        let seconds = targetTime(for: index)
        currentTime = seconds
        if let player {
            seekPrecisely(to: seconds, in: player)
        }
    }

    private func seekPrecisely(to seconds: TimeInterval, in player: AVPlayer) {
        let time = CMTime(seconds: max(0, seconds), preferredTimescale: 600)
        player.seek(to: time, toleranceBefore: .zero, toleranceAfter: .zero)
    }

    private func syncSelectedPhase(for seconds: TimeInterval) {
        guard isPlaying else { return }
        if let matchIndex = phases.firstIndex(where: { phase in
            guard let start = phase.startTime, let end = phase.endTime else { return false }
            return seconds >= start && seconds <= end
        }) {
            selectedIndex = matchIndex
        }
    }
}

#Preview { NavigationStack { FrameReviewView(analysis: MockData.analysis()) } }
