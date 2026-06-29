import ScreenshotToCodexCore
import SwiftUI

struct OverlayView: View {
    @ObservedObject var viewModel: AppViewModel
    let onClose: () -> Void
    let onSend: () -> Void
    @State private var redactionStart: CGPoint?
    @State private var redactionCurrent: CGPoint?

    var body: some View {
        VStack(spacing: 12) {
            header
            screenshotPreview
            controls
            status
        }
        .padding(20)
        .background(Color(nsColor: .windowBackgroundColor))
        .frame(width: 860, height: 760)
        .background(
            RoundedRectangle(cornerRadius: 26, style: .continuous)
                .fill(Color(nsColor: .windowBackgroundColor))
                .shadow(color: .black.opacity(0.22), radius: 30, y: 16)
        )
    }

    private var header: some View {
        HStack {
            VStack(alignment: .leading, spacing: 2) {
                Text("Screenshot to Codex")
                    .font(.title2.weight(.semibold))
                Text(viewModel.screenshotURL?.lastPathComponent ?? "No screenshot selected")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
            }
            Spacer()
            Button(action: onClose) {
                Image(systemName: "xmark")
            }
            .buttonStyle(.borderless)
            .help("Close")
        }
    }

    private var screenshotPreview: some View {
        GeometryReader { geometry in
            ZStack {
                RoundedRectangle(cornerRadius: 18, style: .continuous)
                    .fill(Color.black.opacity(0.08))
                if let image = viewModel.screenshotImage {
                    let imageRect = fittedImageRect(imageSize: image.size, containerSize: geometry.size, padding: 10)
                    Image(nsImage: image)
                        .resizable()
                        .scaledToFit()
                        .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                        .frame(width: imageRect.width, height: imageRect.height)
                        .position(x: imageRect.midX, y: imageRect.midY)
                    redactionLayer(in: imageRect)
                    if viewModel.isRedacting {
                        Color.clear
                            .contentShape(Rectangle())
                            .gesture(redactionGesture(in: imageRect))
                    }
                } else if let url = viewModel.screenshotURL {
                    VStack(spacing: 8) {
                        Image(systemName: "video.badge.waveform")
                            .font(.system(size: 42))
                        Text(url.lastPathComponent)
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                } else {
                    Text("Waiting for screenshot")
                        .foregroundStyle(.secondary)
                }
                if viewModel.isRedacting {
                    VStack {
                        HStack {
                            Label("Drag over private areas", systemImage: "eye.slash")
                                .font(.caption.weight(.semibold))
                                .padding(.horizontal, 10)
                                .padding(.vertical, 6)
                                .background(.regularMaterial)
                                .clipShape(Capsule())
                            Spacer()
                        }
                        Spacer()
                    }
                    .padding(12)
                }
            }
        }
        .frame(height: 360)
    }

    private func redactionLayer(in imageRect: CGRect) -> some View {
        ZStack {
            ForEach(viewModel.redactions) { redaction in
                redactionView(redaction, in: imageRect)
            }
            if let start = redactionStart, let current = redactionCurrent {
                Rectangle()
                    .fill(.black.opacity(0.58))
                    .frame(width: abs(current.x - start.x), height: abs(current.y - start.y))
                    .position(x: (current.x + start.x) / 2, y: (current.y + start.y) / 2)
            }
        }
    }

    private func redactionView(_ redaction: NormalizedRedaction, in imageRect: CGRect) -> some View {
        RoundedRectangle(cornerRadius: 6, style: .continuous)
            .fill(.black.opacity(0.72))
            .frame(width: redaction.width * imageRect.width, height: redaction.height * imageRect.height)
            .position(
                x: imageRect.minX + (redaction.x + redaction.width / 2) * imageRect.width,
                y: imageRect.minY + (redaction.y + redaction.height / 2) * imageRect.height
            )
    }

    private func redactionGesture(in imageRect: CGRect) -> some Gesture {
        DragGesture(minimumDistance: 2)
            .onChanged { value in
                redactionStart = clamp(value.startLocation, to: imageRect)
                redactionCurrent = clamp(value.location, to: imageRect)
            }
            .onEnded { value in
                let start = clamp(value.startLocation, to: imageRect)
                let end = clamp(value.location, to: imageRect)
                let rect = CGRect(
                    x: min(start.x, end.x),
                    y: min(start.y, end.y),
                    width: abs(end.x - start.x),
                    height: abs(end.y - start.y)
                )
                viewModel.addRedaction(NormalizedRedaction(
                    x: (rect.minX - imageRect.minX) / imageRect.width,
                    y: (rect.minY - imageRect.minY) / imageRect.height,
                    width: rect.width / imageRect.width,
                    height: rect.height / imageRect.height
                ))
                redactionStart = nil
                redactionCurrent = nil
            }
    }

    private func fittedImageRect(imageSize: CGSize, containerSize: CGSize, padding: CGFloat) -> CGRect {
        guard imageSize.width > 0, imageSize.height > 0 else {
            return CGRect(origin: .zero, size: containerSize)
        }
        let available = CGSize(width: containerSize.width - padding * 2, height: containerSize.height - padding * 2)
        let scale = min(available.width / imageSize.width, available.height / imageSize.height)
        let size = CGSize(width: imageSize.width * scale, height: imageSize.height * scale)
        return CGRect(
            x: (containerSize.width - size.width) / 2,
            y: (containerSize.height - size.height) / 2,
            width: size.width,
            height: size.height
        )
    }

    private func clamp(_ point: CGPoint, to rect: CGRect) -> CGPoint {
        CGPoint(
            x: min(max(point.x, rect.minX), rect.maxX),
            y: min(max(point.y, rect.minY), rect.maxY)
        )
    }

    private var contextStrip: some View {
        HStack(spacing: 8) {
            Label(viewModel.captureContext.activeApp.isEmpty ? "Screen context" : viewModel.captureContext.activeApp, systemImage: "sparkle.magnifyingglass")
            if !viewModel.captureContext.windowTitle.isEmpty {
                Text(viewModel.captureContext.windowTitle)
                    .lineLimit(1)
            } else {
                Text("No window title")
            }
            Spacer()
            if !viewModel.captureContext.gitBranch.isEmpty {
                Text(viewModel.captureContext.gitBranch)
            }
        }
        .font(.caption)
        .foregroundStyle(.secondary)
    }

    private var controls: some View {
        VStack(spacing: 10) {
            HStack(spacing: 8) {
                Image(systemName: "macwindow")
                Picker("Target", selection: $viewModel.selectedTarget) {
                    ForEach(VisibleChatTarget.allCases) { target in
                        Text(target.displayName).tag(target)
                    }
                }
                .pickerStyle(.menu)
                .labelsHidden()
                Picker("Chat", selection: $viewModel.selectedDestinationID) {
                    ForEach(viewModel.chatDestinations) { destination in
                        Text(destination.title).tag(destination.id)
                    }
                }
                .pickerStyle(.menu)
                .labelsHidden()
                .frame(maxWidth: 340)
                Spacer()
            }
            .foregroundStyle(.secondary)
            .font(.caption)

            presetRow
            actionRow
            contextStrip

            HStack(spacing: 10) {
                promptField
                Button {
                    viewModel.toggleDictation()
                } label: {
                    Image(systemName: viewModel.isListening ? "stop.fill" : "mic.fill")
                        .frame(width: 24, height: 24)
                }
                .buttonStyle(.bordered)
                .clipShape(Circle())
                .help(viewModel.isListening ? "Stop dictation" : "Dictate prompt")

                Button {
                    onSend()
                    viewModel.send()
                } label: {
                    Image(systemName: "paperplane.fill")
                        .frame(width: 24, height: 24)
                }
                .buttonStyle(.borderedProminent)
                .clipShape(Circle())
                .disabled(!viewModel.canSend)
                .help("Send to the selected chat")
            }
        }
    }

    private var presetRow: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                ForEach(PromptPreset.allCases) { preset in
                    Button(preset.title) {
                        viewModel.selectedPreset = preset
                    }
                    .buttonStyle(.bordered)
                    .controlSize(.small)
                    .tint(viewModel.selectedPreset == preset ? .accentColor : .secondary)
                }
            }
        }
    }

    private var actionRow: some View {
        HStack(spacing: 8) {
            Button {
                viewModel.setBeforeFromCurrent()
            } label: {
                Label("Before", systemImage: "square.on.square")
            }
            .disabled(viewModel.screenshotImage == nil)

            Button {
                viewModel.isRedacting.toggle()
            } label: {
                Label("Redact", systemImage: viewModel.isRedacting ? "eye.slash.fill" : "eye.slash")
            }
            .disabled(viewModel.screenshotImage == nil)

            Button {
                viewModel.clearRedactions()
            } label: {
                Image(systemName: "eraser")
            }
            .disabled(viewModel.redactions.isEmpty)
            .help("Clear redactions")

            if viewModel.beforeURL != nil {
                Button {
                    viewModel.clearBefore()
                } label: {
                    Label("Clear Before", systemImage: "xmark.square")
                }
            }

            Spacer()

            if let before = viewModel.beforeURL {
                Label(before.lastPathComponent, systemImage: "checkmark.square")
                    .lineLimit(1)
                    .foregroundStyle(.secondary)
            }
        }
        .font(.caption)
    }

    private var promptField: some View {
        ZStack(alignment: .topLeading) {
            RoundedRectangle(cornerRadius: 24, style: .continuous)
                .fill(Color(nsColor: .textBackgroundColor).opacity(0.82))
                .overlay(
                    RoundedRectangle(cornerRadius: 24, style: .continuous)
                        .stroke(Color.primary.opacity(0.08))
                )
            if viewModel.prompt.isEmpty {
                Text("Tell Codex what to do with this screenshot...")
                    .foregroundStyle(.secondary)
                    .padding(.horizontal, 16)
                    .padding(.vertical, 13)
            }
            TextEditor(text: $viewModel.prompt)
                .scrollContentBackground(.hidden)
                .font(.body)
                .padding(.horizontal, 10)
                .padding(.vertical, 7)
        }
        .frame(height: 74)
    }

    private var status: some View {
        VStack(spacing: 4) {
            HStack {
                if viewModel.isSending {
                    ProgressView()
                        .scaleEffect(0.75)
                }
                Text(viewModel.statusText)
                    .foregroundStyle(.secondary)
                    .font(.caption)
                    .lineLimit(1)
                Spacer()
            }
            if !viewModel.sendEvents.isEmpty {
                HStack {
                    ForEach(viewModel.sendEvents, id: \.self) { event in
                        Text(event)
                            .lineLimit(1)
                            .padding(.horizontal, 8)
                            .padding(.vertical, 4)
                            .background(Color.black.opacity(0.06))
                            .clipShape(Capsule())
                    }
                    Spacer()
                }
            }
        }
    }
}
