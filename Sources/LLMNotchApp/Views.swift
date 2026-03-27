import SwiftUI

struct NotchRootView: View {
    @EnvironmentObject private var store: ReadySessionsStore
    @EnvironmentObject private var model: AppModel
    @State private var isExpanded = false
    @State private var window: NSWindow?
    @State private var measuredSize: CGSize = .zero
    @State private var dragStartMouseLocation: CGPoint?
    @State private var dragStartWindowOrigin: CGPoint?
    @State private var didDrag = false
    private let islandSpring = Animation.spring(response: 0.34, dampingFraction: 0.86)
    private let triggerHeight: CGFloat = 46
    private let expandedWidth: CGFloat = 460
    private let topRowWidth: CGFloat = 460

    var body: some View {
        VStack(spacing: 0) {
            HStack(spacing: 0) {
                Spacer(minLength: 0)

                Button {
                    if didDrag {
                        didDrag = false
                        return
                    }

                    withAnimation(islandSpring) {
                        isExpanded.toggle()
                    }
                } label: {
                    HStack(spacing: 12) {
                        Circle()
                            .fill(summaryIndicatorColor)
                            .frame(width: 10, height: 10)

                        Text(summaryText)
                            .font(.system(size: 15, weight: .semibold, design: .rounded))
                            .foregroundStyle(.white)
                            .lineLimit(1)

                        Image(systemName: isExpanded ? "chevron.up" : "chevron.down")
                            .font(.system(size: 12, weight: .semibold))
                            .foregroundStyle(.white.opacity(0.72))
                    }
                    .padding(.horizontal, 18)
                    .frame(height: triggerHeight)
                    .background(
                        Capsule()
                            .fill(Color.black)
                            .shadow(color: .black.opacity(0.36), radius: 20, y: 8)
                    )
                }
                .buttonStyle(.plain)
                .fixedSize(horizontal: true, vertical: false)
            }
            .frame(width: topRowWidth, alignment: .trailing)

            if isExpanded, !store.readySessions.isEmpty {
                VStack(spacing: 8) {
                    ForEach(store.readySessions) { session in
                        ReadySessionRow(session: session)
                    }
                }
                .padding(12)
                .frame(width: expandedWidth)
                .background(
                    RoundedRectangle(cornerRadius: 24, style: .continuous)
                        .fill(Color.black)
                )
                .clipShape(RoundedRectangle(cornerRadius: 24, style: .continuous))
                .shadow(color: .black.opacity(0.34), radius: 24, y: 10)
                .padding(.top, 8)
                .transition(
                    .asymmetric(
                        insertion: .offset(y: -10).combined(with: .opacity).combined(with: .scale(scale: 0.98, anchor: .top)),
                        removal: .offset(y: -6).combined(with: .opacity)
                    )
                )
            }
        }
        .fixedSize(horizontal: false, vertical: true)
        .animation(islandSpring, value: isExpanded)
        .background(
            GeometryReader { proxy in
                Color.clear
                    .preference(key: ContentSizePreferenceKey.self, value: proxy.size)
            }
        )
        .onPreferenceChange(ContentSizePreferenceKey.self) { newSize in
            guard newSize != .zero else { return }
            measuredSize = newSize
            updateWindowSize()
        }
        .background(
            WindowAccessor { resolvedWindow in
                if window !== resolvedWindow {
                    window = resolvedWindow
                    updateWindowSize()
                }
            }
        )
        .simultaneousGesture(
            DragGesture(minimumDistance: 6)
                .onChanged { _ in
                    guard let window else { return }

                    let mouseLocation = NSEvent.mouseLocation
                    if dragStartMouseLocation == nil {
                        dragStartMouseLocation = mouseLocation
                        dragStartWindowOrigin = window.frame.origin
                    }

                    guard let dragStartMouseLocation, let dragStartWindowOrigin else { return }
                    let deltaX = mouseLocation.x - dragStartMouseLocation.x
                    let deltaY = mouseLocation.y - dragStartMouseLocation.y

                    if abs(deltaX) > 3 || abs(deltaY) > 3 {
                        didDrag = true
                    }

                    window.setFrameOrigin(
                        CGPoint(
                            x: dragStartWindowOrigin.x + deltaX,
                            y: dragStartWindowOrigin.y + deltaY
                        )
                    )
                }
                .onEnded { _ in
                    if let window {
                        window.saveFrame(usingName: "LLMNotchPanel")
                    }

                    dragStartMouseLocation = nil
                    dragStartWindowOrigin = nil

                    DispatchQueue.main.asyncAfter(deadline: .now() + 0.05) {
                        didDrag = false
                    }
                }
        )
    }

    private func updateWindowSize() {
        guard let window, measuredSize != .zero else { return }
        let nextSize = CGSize(width: ceil(measuredSize.width), height: ceil(measuredSize.height))
        guard window.contentLayoutRect.size != nextSize else { return }

        var frame = window.frameRect(forContentRect: NSRect(origin: .zero, size: nextSize))
        frame.origin.x = window.frame.origin.x
        frame.origin.y = window.frame.maxY - frame.height
        window.setFrame(frame, display: true)
    }

    private var summaryText: String {
        let workingSessions = store.readySessions.filter { $0.status == .inProgress }
        let readySessions = store.readySessions.filter { $0.status == .ready }

        var segments: [String] = []
        let workingCount = workingSessions.count
        let readyCount = readySessions.count

        if workingCount > 0 {
            segments.append("(\(workingCount)) Working")
        }
        if readyCount > 0 {
            segments.append("(\(readyCount)) Ready")
        }

        if segments.isEmpty {
            return "No open sessions"
        }

        return segments.joined(separator: ", ")
    }

    private var summaryIndicatorColor: Color {
        if store.readySessions.contains(where: { $0.status == .inProgress }) {
            return .orange
        }
        if store.readySessions.contains(where: { $0.status == .ready }) {
            return .green
        }
        return Color.gray.opacity(0.45)
    }
}

private struct ContentSizePreferenceKey: PreferenceKey {
    static let defaultValue: CGSize = .zero

    static func reduce(value: inout CGSize, nextValue: () -> CGSize) {
        value = nextValue()
    }
}

struct ReadySessionRow: View {
    let session: ReadySession

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: 8) {
                Text(session.source.label)
                    .font(.system(size: 11, weight: .bold, design: .rounded))
                    .padding(.horizontal, 8)
                    .padding(.vertical, 4)
                    .background(statusColor.opacity(0.18), in: Capsule())
                    .foregroundStyle(statusColor)

                Text(session.kind.label)
                    .font(.system(size: 11, weight: .semibold, design: .rounded))
                    .foregroundStyle(.white.opacity(0.62))

                Text(session.status.label)
                    .font(.system(size: 11, weight: .semibold, design: .rounded))
                    .foregroundStyle(statusColor.opacity(0.95))

                Spacer()

                Text(session.relativeTime)
                    .font(.system(size: 11, weight: .medium, design: .rounded))
                    .foregroundStyle(.white.opacity(0.5))
            }

            Text(session.title)
                .font(.system(size: 14, weight: .semibold, design: .rounded))
                .foregroundStyle(.white)
                .lineLimit(1)

            Text(session.subtitle)
                .font(.system(size: 12, weight: .medium, design: .rounded))
                .foregroundStyle(.white.opacity(0.62))
                .lineLimit(1)

            Text(session.detail)
                .font(.system(size: 12, weight: .regular, design: .rounded))
                .foregroundStyle(.white.opacity(0.82))
                .lineLimit(2)
        }
        .padding(12)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(
            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .fill(Color(red: 0.08, green: 0.08, blue: 0.09))
        )
    }

    private var sourceColor: Color {
        switch session.source {
        case .claude:
            return Color.orange
        case .codex:
            return Color.green
        }
    }

    private var statusColor: Color {
        switch session.status {
        case .ready:
            return Color.green
        case .inProgress:
            return Color.orange
        }
    }
}

struct MenuBarStatusView: View {
    @ObservedObject var model: AppModel

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(model.store.readyCount == 1 ? "1 open session" : "\(model.store.readyCount) open sessions")
                .font(.headline)

            Button("Refresh Now") {
                Task {
                    await model.store.refresh()
                }
            }

            Button(model.isHidden ? "Show Panel" : "Hide Panel") {
                if model.isHidden {
                    model.showPanel()
                } else {
                    model.hidePanel()
                }
            }

            Divider()

            Button("Quit LLMNotch") {
                NSApplication.shared.terminate(nil)
            }
        }
        .padding(8)
        .frame(width: 220)
    }
}

struct WindowAccessor: NSViewRepresentable {
    let onResolve: (NSWindow?) -> Void

    func makeNSView(context: Context) -> NSView {
        let view = NSView()
        DispatchQueue.main.async {
            onResolve(view.window)
        }
        return view
    }

    func updateNSView(_ nsView: NSView, context: Context) {
        DispatchQueue.main.async {
            onResolve(nsView.window)
        }
    }
}
