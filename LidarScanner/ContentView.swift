import SwiftUI
import RealityKit

struct ARViewContainer: UIViewRepresentable {
    let controller: ScanController
    func makeUIView(context: Context) -> ARView { controller.arView }
    func updateUIView(_ uiView: ARView, context: Context) {}
}

struct ContentView: View {
    @StateObject private var controller = ScanController()
    @State private var format: ExportFormat = ExportFormat.available.first ?? .obj
    @State private var showShare = false

    var body: some View {
        ZStack {
            ARViewContainer(controller: controller)
                .ignoresSafeArea()

            VStack {
                statusBar
                Spacer()
                controls
            }
            .padding()

            if controller.isExporting {
                ProgressView("Exporteren…")
                    .padding()
                    .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 12))
            }
        }
        .onChange(of: controller.exportURL) { url in
            showShare = url != nil
        }
        .sheet(isPresented: $showShare, onDismiss: { controller.exportURL = nil }) {
            if let url = controller.exportURL {
                ShareSheet(items: [url])
            }
        }
        .alert("Let op", isPresented: Binding(
            get: { controller.errorMessage != nil },
            set: { if !$0 { controller.errorMessage = nil } }
        )) {
            Button("OK", role: .cancel) {}
        } message: {
            Text(controller.errorMessage ?? "")
        }
    }

    private var statusBar: some View {
        VStack(spacing: 4) {
            if !ScanController.isSupported {
                Text("Geen LiDAR gevonden op dit toestel")
                    .font(.headline)
            } else {
                Text(stateText).font(.headline)
                Text("\(controller.meshCount) stukken · \(controller.faceCount.formatted()) driehoeken")
                    .font(.caption)
                if !controller.trackingMessage.isEmpty {
                    Text(controller.trackingMessage)
                        .font(.caption)
                        .foregroundStyle(.yellow)
                }
            }
        }
        .padding(10)
        .frame(maxWidth: .infinity)
        .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 12))
    }

    private var stateText: String {
        switch controller.state {
        case .idle: return "Klaar om te scannen"
        case .scanning: return "Bezig met scannen…"
        case .paused: return "Gepauzeerd"
        }
    }

    private var controls: some View {
        VStack(spacing: 12) {
            HStack(spacing: 12) {
                switch controller.state {
                case .idle:
                    Button { controller.start() } label: {
                        Label("Start scan", systemImage: "record.circle")
                            .frame(maxWidth: .infinity)
                    }
                    .buttonStyle(.borderedProminent)
                case .scanning:
                    Button { controller.pause() } label: {
                        Label("Pauze", systemImage: "pause.circle")
                            .frame(maxWidth: .infinity)
                    }
                    .buttonStyle(.borderedProminent)
                case .paused:
                    Button { controller.start() } label: {
                        Label("Doorgaan", systemImage: "play.circle")
                            .frame(maxWidth: .infinity)
                    }
                    .buttonStyle(.borderedProminent)
                }
                Button(role: .destructive) { controller.reset() } label: {
                    Label("Opnieuw", systemImage: "arrow.counterclockwise")
                        .frame(maxWidth: .infinity)
                }
                .buttonStyle(.bordered)
                .disabled(controller.state == .idle)
            }

            HStack(spacing: 12) {
                Picker("Formaat", selection: $format) {
                    ForEach(ExportFormat.available) { f in
                        Text(f.label).tag(f)
                    }
                }
                .pickerStyle(.segmented)

                Button { controller.export(format: format) } label: {
                    Label("Exporteer", systemImage: "square.and.arrow.up")
                }
                .buttonStyle(.borderedProminent)
                .tint(.green)
                .disabled(controller.state == .idle || controller.isExporting)
            }
        }
        .padding(12)
        .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 16))
    }
}

struct ShareSheet: UIViewControllerRepresentable {
    let items: [Any]
    func makeUIViewController(context: Context) -> UIActivityViewController {
        UIActivityViewController(activityItems: items, applicationActivities: nil)
    }
    func updateUIViewController(_ uiViewController: UIActivityViewController, context: Context) {}
}
