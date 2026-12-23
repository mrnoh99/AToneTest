import SwiftUI

/// 부채꼴 고리. 누르는 영역으로 쓴다.
struct RingSector: Shape {
    let center: Angle
    let width: Angle
    var innerRatio = 0.4

    func path(in rect: CGRect) -> Path {
        let radius = min(rect.width, rect.height) / 2
        let middle = CGPoint(x: rect.midX, y: rect.midY)
        var path = Path()
        path.addArc(center: middle, radius: radius, startAngle: center - width / 2, endAngle: center + width / 2, clockwise: false)
        path.addArc(center: middle, radius: radius * innerRatio, startAngle: center + width / 2, endAngle: center - width / 2, clockwise: true)
        path.closeSubpath()
        return path
    }
}

/// 보기들이 둘러진 레코드판.
struct RecordView: View {
    let session: Session

    var body: some View {
        GeometryReader { geo in
            let size = min(geo.size.width, geo.size.height)
            ZStack {
                disc(size)
                if !session.isPlayingCadence || session.phase != .intro {
                    Pulse(trigger: session.pulse)
                }
                ForEach(session.choices) { choice in
                    segment(choice, size: size)
                }
                CenterLabel(session: session, size: size * 0.38)
            }
            .frame(width: size, height: size)
            .position(x: geo.size.width / 2, y: geo.size.height / 2)
        }
        .aspectRatio(1, contentMode: .fit)
    }

    private func disc(_ size: CGFloat) -> some View {
        ZStack {
            Circle().fill(Color(white: 0.055))
            // 판에 비치는 빛
            Circle().fill(AngularGradient(
                colors: [.white.opacity(0.07), .clear, .white.opacity(0.05), .clear, .white.opacity(0.07), .clear, .white.opacity(0.05), .clear, .white.opacity(0.07)],
                center: .center))
            ForEach(0..<18, id: \.self) { ring in
                Circle()
                    .stroke(.white.opacity(ring % 3 == 0 ? 0.08 : 0.04), lineWidth: 0.7)
                    .padding(size * (0.015 + 0.0165 * CGFloat(ring)))
            }
            Circle().stroke(.white.opacity(0.28), lineWidth: 1)
        }
        .accessibilityHidden(true)
    }

    private func segment(_ choice: Choice, size: CGFloat) -> some View {
        let count = session.choices.count
        let slot = 360 / Double(count)
        // 두 개일 때는 왼쪽·오른쪽, 그 밖에는 맨 위부터 시계 방향
        let angle = Angle.degrees((count == 2 ? 180 : -90) + slot * Double(choice.id))
        let mark = session.mark(for: choice.id)
        let color = mark == .wrong ? Theme.wrong : Theme.color(choice.id, of: count)
        let gap = min(6, slot * 0.12)
        let radius = size / 2
        let labelRadius = radius * 0.735
        let titleSize = size * (count > 8 ? 0.046 : 0.068)
        let bright = mark == .lit || mark == .wrong

        return Button { session.tap(choice.id) } label: {
            ZStack {
                Circle()
                    .fill(color.opacity(bright ? 0.5 : mark == .normal ? 0.16 : 0.04))
                    .frame(width: size * 0.26)
                    .blur(radius: size * 0.055)
                    .offset(x: cos(angle.radians) * radius * 0.82, y: sin(angle.radians) * radius * 0.82)

                Circle()
                    .trim(from: 0, to: (slot - gap) / 360)
                    .stroke(color.opacity(mark == .dim ? 0 : 1), style: StrokeStyle(lineWidth: size * (bright ? 0.017 : 0.01)))
                    .rotationEffect(angle - .degrees((slot - gap) / 2))
                    .padding(size * 0.018)

                VStack(spacing: size * 0.004) {
                    Text(choice.title)
                        .font(.system(size: titleSize, weight: .bold, design: .rounded))
                    Text(choice.subtitle)
                        .font(.system(size: titleSize * 0.52, weight: .semibold, design: .rounded))
                        .opacity(0.8)
                }
                .lineLimit(1)
                .fixedSize()
                .foregroundStyle(bright ? AnyShapeStyle(.white) : AnyShapeStyle(color.opacity(mark == .dim ? 0.45 : 1)))
                .scaleEffect(mark == .lit ? 1.12 : 1)
                .offset(x: cos(angle.radians) * labelRadius, y: sin(angle.radians) * labelRadius)
            }
            .frame(width: size, height: size)
            .contentShape(RingSector(center: angle, width: .degrees(slot)))
        }
        .buttonStyle(.plain)
        .accessibilityLabel("\(choice.title), \(choice.subtitle)")
        .accessibilityAddTraits(mark == .lit ? .isSelected : [])
        .animation(.easeOut(duration: 0.22), value: mark)
    }
}

/// 소리가 날 때 가운데에서 퍼지는 고리.
private struct Pulse: View {
    struct Frame {
        var scale = 0.38
        var opacity = 0.0
    }

    let trigger: Int
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        let strength = reduceMotion ? 0.0 : 1.0
        Circle()
            .stroke(.white, lineWidth: 2)
            .keyframeAnimator(initialValue: Frame(), trigger: trigger) { view, value in
                view.scaleEffect(value.scale).opacity(value.opacity * strength)
            } keyframes: { _ in
                KeyframeTrack(\.scale) {
                    MoveKeyframe(0.38)
                    CubicKeyframe(0.98, duration: 0.9)
                }
                KeyframeTrack(\.opacity) {
                    MoveKeyframe(0.45)
                    LinearKeyframe(0, duration: 0.9)
                }
            }
            .allowsHitTesting(false)
            .accessibilityHidden(true)
    }
}

private struct CenterLabel: View {
    let session: Session
    let size: CGFloat

    private var content: (title: String, detail: String, color: Color) {
        let neutral = Color(red: 0.5, green: 0.66, blue: 0.8)
        if session.isPlayingCadence { return (session.key.tonic.name, "기준 화음", neutral) }
        if let shown = session.shown {
            let reveal = session.reveal!
            return (reveal.title, reveal.detail, Theme.color(shown, of: session.choices.count))
        }
        switch session.phase {
        case .finished:
            return ("\(session.score)/\(Level.questionCount)", session.isPassed ? "통과" : "한 번 더",
                    session.isPassed ? Theme.color(0, of: 6) : neutral)
        case .question:
            if let claim = session.claim { return ("\(claim)?", "맞나요?", neutral) }
            return ("?", "들어 보세요", neutral)
        case .intro:
            return ("?", "들어 보세요", neutral)
        default:
            return session.level.isTonal ? (session.key.tonic.name, "장조", neutral) : ("♪", session.level.section.rawValue, neutral)
        }
    }

    var body: some View {
        let content = content
        ZStack {
            Circle().fill(content.color)
                .shadow(color: content.color.opacity(0.45), radius: size * 0.12)
            Circle().stroke(.black.opacity(0.2), lineWidth: 1).padding(size * 0.03)
            Circle().fill(.black.opacity(0.85))
                .frame(width: size * 0.07)
                .offset(y: -size * 0.36)
            VStack(spacing: size * 0.02) {
                Text(content.title)
                    .font(.system(size: size * 0.36, weight: .heavy, design: .rounded))
                    .minimumScaleFactor(0.4)
                Text(content.detail)
                    .font(.system(size: size * 0.1, weight: .bold, design: .rounded))
                    .minimumScaleFactor(0.6)
            }
            .lineLimit(1)
            .foregroundStyle(.black.opacity(0.85))
            .padding(.horizontal, size * 0.1)
            .offset(y: size * 0.03)
        }
        .frame(width: size, height: size)
        .animation(.easeOut(duration: 0.2), value: content.title)
        .accessibilityElement(children: .combine)
    }
}
