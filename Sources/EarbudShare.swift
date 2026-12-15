import AppKit
import Combine
import CoreAudio
import SwiftUI

@MainActor
final class ShareModel: ObservableObject {
    @Published private(set) var devices: [OutputDevice] = []
    @Published private(set) var selected: Set<String> = []
    @Published private(set) var currentOutput: String?
    @Published private(set) var isStarting = false
    @Published private(set) var isSharing = false
    @Published private(set) var message: String?

    private struct Session {
        let output: AudioDeviceID
        let previousUID: String?
        let members: Set<AudioDeviceID>
    }

    private var session: Session?

    var canStart: Bool {
        selected.count >= 2 && session == nil && !isStarting
    }

    func refresh() {
        guard !isStarting else { return }
        do {
            let outputs = try AudioRouting.outputs()
            let currentID = try AudioRouting.defaultOutput()
            updateSnapshot(outputs, currentID: currentID)

            if let session, isSharing {
                let available = Set(devices.map(\.id))
                if !session.members.isSubset(of: available) {
                    stop(reason: "An earbud disconnected. Reconnect it, then start sharing again.")
                } else if currentID != session.output {
                    stop(reason: "The Mac’s output changed. Start sharing again to use the earbuds.")
                }
            }
        } catch {
            message = error.localizedDescription
        }
    }

    private func updateSnapshot(_ outputs: [OutputDevice], currentID: AudioDeviceID) {
        let bluetooth = outputs.filter(\.isBluetooth).sorted {
            let order = $0.name.localizedStandardCompare($1.name)
            return order == .orderedSame ? $0.uid < $1.uid : order == .orderedAscending
        }
        if devices != bluetooth { devices = bluetooth }
        let available = selected.intersection(bluetooth.map(\.uid))
        if selected != available { selected = available }
        let name = outputs.first { $0.id == currentID }?.name
        if currentOutput != name { currentOutput = name }
    }

    func toggle(_ uid: String, on: Bool) {
        guard session == nil, !isStarting else { return }
        if on {
            selected.insert(uid)
        } else {
            selected.remove(uid)
        }
        message = nil
    }

    func selectAll() {
        guard session == nil, !isStarting else { return }
        selected = Set(devices.map(\.uid))
        message = nil
    }

    func start() async {
        guard canStart else { return }
        isStarting = true
        message = nil
        let requested = selected
        defer {
            isStarting = false
            refresh()
        }

        do {
            let outputs = try AudioRouting.outputs()
            let previousID = try AudioRouting.defaultOutput()
            let previous = outputs.first { $0.id == previousID }
            updateSnapshot(outputs, currentID: previousID)
            guard selected == requested else { throw RoutingError.selectedDeviceDisconnected }

            var chosen = devices.filter { selected.contains($0.uid) }
            if let index = chosen.firstIndex(where: { $0.id == previousID }), index > 0 {
                chosen.insert(chosen.remove(at: index), at: 0)
            }

            let output = try AudioRouting.createSharedOutput(chosen)
            let members = Set(chosen.map(\.id))
            session = Session(output: output, previousUID: previous?.uid, members: members)

            let isReady = try await waitForAudio {
                guard let active = try? AudioRouting.activeSubdevices(of: output) else { return false }
                return Set(active) == members && AudioRouting.hasDefaultOutputCapability(output)
            }
            guard isReady else { throw RoutingError.outputNotReady }

            try AudioRouting.setDefaultOutput(output)
            let switched = try await waitForAudio {
                (try? AudioRouting.defaultOutput()) == output
            }
            guard switched else { throw RoutingError.outputNotReady }
            isSharing = true
        } catch {
            stop(reason: error.localizedDescription)
        }
    }

    private func waitForAudio(_ condition: () -> Bool) async throws -> Bool {
        for _ in 0..<20 {
            if condition() { return true }
            try await Task.sleep(for: .milliseconds(100))
        }
        return condition()
    }

    func stop(reason: String? = nil) {
        var notice = reason
        if let session {
            do {
                if try AudioRouting.defaultOutput() == session.output,
                   let previous = try AudioRouting.outputs().first(where: { $0.uid == session.previousUID }) {
                    try AudioRouting.setDefaultOutput(previous.id)
                }
            } catch {
                notice = [notice, error.localizedDescription].compactMap { $0 }.joined(separator: " ")
            }
            do {
                try AudioRouting.destroySharedOutput(session.output)
                self.session = nil
                isSharing = false
            } catch {
                isSharing = true
                notice = [notice, error.localizedDescription].compactMap { $0 }.joined(separator: " ")
            }
        }
        message = notice
        if let outputs = try? AudioRouting.outputs(), let id = try? AudioRouting.defaultOutput() {
            updateSnapshot(outputs, currentID: id)
        }
    }
}

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate {
    let model = ShareModel()

    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool {
        true
    }

    func applicationWillTerminate(_ notification: Notification) {
        model.stop()
    }
}

@main
struct EarbudShareApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) private var delegate

    var body: some Scene {
        Window("Earbud Share", id: "earbud-share") {
            ShareView(model: delegate.model)
                .frame(width: 470)
        }
        .windowResizability(.contentSize)
    }
}

struct ShareView: View {
    @ObservedObject var model: ShareModel
    private let refreshTimer = Timer.publish(every: 1, on: .main, in: .common).autoconnect()

    var body: some View {
        VStack(alignment: .leading, spacing: 19) {
            HStack(spacing: 14) {
                Image(systemName: "headphones")
                    .font(.system(size: 24, weight: .medium))
                    .foregroundStyle(Color.accentColor)
                    .frame(width: 48, height: 48)
                    .background(Color.accentColor.opacity(0.12), in: RoundedRectangle(cornerRadius: 13))
                    .accessibilityHidden(true)
                VStack(alignment: .leading, spacing: 4) {
                    Text("Share your Mac’s audio")
                        .font(.system(size: 23, weight: .semibold))
                    Text("Play the same sound through multiple Bluetooth earbuds.")
                        .foregroundStyle(.secondary)
                }
            }

            VStack(alignment: .leading, spacing: 9) {
                HStack {
                    Text("Bluetooth audio devices")
                        .font(.headline)
                    Spacer()
                    if !model.devices.isEmpty {
                        Button("Select All", action: model.selectAll)
                            .disabled(model.isStarting || model.isSharing || model.selected.count == model.devices.count)
                    }
                }
                deviceList
            }

            if let message = model.message {
                Label(message, systemImage: "exclamationmark.circle")
                    .foregroundStyle(.orange)
                    .font(.callout)
                    .fixedSize(horizontal: false, vertical: true)
            }

            Divider()
            controls
        }
        .padding(24)
        .onAppear { model.refresh() }
        .onReceive(refreshTimer) { _ in model.refresh() }
    }

    @ViewBuilder
    private var deviceList: some View {
        if model.devices.isEmpty {
            VStack(alignment: .leading, spacing: 8) {
                Text("No Bluetooth audio connected")
                    .fontWeight(.medium)
                Text("Connect each pair in Bluetooth settings. The pairs will appear here when they’re ready to play audio.")
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
                Button("Open Bluetooth Settings") {
                    if let settings = URL(string: "x-apple.systempreferences:com.apple.BluetoothSettings") {
                        NSWorkspace.shared.open(settings)
                    }
                }
                .padding(.top, 2)
            }
            .padding(14)
            .frame(maxWidth: .infinity, minHeight: 158, alignment: .leading)
            .background(.quaternary.opacity(0.5), in: RoundedRectangle(cornerRadius: 10))
        } else {
            ScrollView {
                VStack(alignment: .leading, spacing: 0) {
                    ForEach(model.devices) { device in
                        if device.id != model.devices.first?.id {
                            Divider().padding(.horizontal, 12)
                        }
                        Toggle(isOn: Binding(
                            get: { model.selected.contains(device.uid) },
                            set: { model.toggle(device.uid, on: $0) }
                        )) {
                            Label(device.name, systemImage: "headphones")
                                .lineLimit(1)
                                .help(device.name)
                                .frame(maxWidth: .infinity, alignment: .leading)
                        }
                        .toggleStyle(.checkbox)
                        .padding(.horizontal, 12)
                        .frame(minHeight: 37)
                    }
                }
            }
            .frame(height: 158)
            .background(.quaternary.opacity(0.5), in: RoundedRectangle(cornerRadius: 10))
            .disabled(model.isStarting || model.isSharing)
        }
    }

    private var controls: some View {
        HStack(spacing: 12) {
            VStack(alignment: .leading, spacing: 4) {
                if model.isSharing {
                    Label("Sharing with \(model.selected.count) devices", systemImage: "waveform")
                        .foregroundStyle(Color.accentColor)
                        .fontWeight(.medium)
                } else {
                    Text(model.currentOutput ?? "Waiting for audio devices")
                        .fontWeight(.medium)
                        .lineLimit(1)
                    Text(model.devices.isEmpty ? "Current output" : "\(model.selected.count) selected · Choose at least 2")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }
            Spacer(minLength: 14)
            if model.isStarting {
                ProgressView()
                    .controlSize(.small)
                    .accessibilityLabel("Starting audio sharing")
            }
            if model.isSharing {
                Button("Stop Sharing") { model.stop() }
                    .buttonStyle(.borderedProminent)
                    .controlSize(.large)
            } else {
                Button("Start Sharing") { Task { await model.start() } }
                    .buttonStyle(.borderedProminent)
                    .controlSize(.large)
                    .disabled(!model.canStart)
            }
        }
        .frame(minHeight: 33)
    }
}
