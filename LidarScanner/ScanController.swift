import ARKit
import RealityKit
import SwiftUI

/// Beheert de AR-sessie: starten, pauzeren, opnieuw beginnen en exporteren.
@MainActor
final class ScanController: NSObject, ObservableObject, ARSessionDelegate {
    enum State { case idle, scanning, paused }

    @Published var state: State = .idle
    @Published var meshCount = 0
    @Published var faceCount = 0
    @Published var trackingMessage = ""
    @Published var exportURL: URL?
    @Published var errorMessage: String?
    @Published var isExporting = false

    let arView: ARView

    static var isSupported: Bool {
        ARWorldTrackingConfiguration.supportsSceneReconstruction(.mesh)
    }

    override init() {
        arView = ARView(frame: .zero, cameraMode: .ar, automaticallyConfigureSession: false)
        super.init()
        arView.session.delegate = self
        arView.renderOptions.insert(.disableMotionBlur)
        arView.environment.sceneUnderstanding.options = []
        arView.debugOptions.insert(.showSceneUnderstanding)
    }

    private func makeConfiguration() -> ARWorldTrackingConfiguration {
        let config = ARWorldTrackingConfiguration()
        config.sceneReconstruction = .mesh
        config.environmentTexturing = .none
        config.planeDetection = []
        if ARWorldTrackingConfiguration.supportsFrameSemantics(.sceneDepth) {
            config.frameSemantics.insert(.sceneDepth)
        }
        return config
    }

    func start() {
        guard Self.isSupported else {
            errorMessage = "Dit toestel heeft geen LiDAR-sensor."
            return
        }
        let options: ARSession.RunOptions = state == .paused ? [] : [.resetTracking, .removeExistingAnchors]
        arView.session.run(makeConfiguration(), options: options)
        arView.debugOptions.insert(.showSceneUnderstanding)
        state = .scanning
    }

    func pause() {
        arView.session.pause()
        state = .paused
    }

    func reset() {
        arView.session.run(makeConfiguration(), options: [.resetTracking, .removeExistingAnchors])
        meshCount = 0
        faceCount = 0
        state = .scanning
    }

    func export(format: ExportFormat) {
        let anchors = (arView.session.currentFrame?.anchors ?? []).compactMap { $0 as? ARMeshAnchor }
        guard !anchors.isEmpty else {
            errorMessage = "Er is nog niets gescand. Start een scan en beweeg langzaam rond het object."
            return
        }
        isExporting = true
        Task.detached(priority: .userInitiated) {
            do {
                let url = try MeshExporter.export(anchors: anchors, format: format)
                await MainActor.run {
                    self.exportURL = url
                    self.isExporting = false
                }
            } catch {
                await MainActor.run {
                    self.errorMessage = "Exporteren mislukt: \(error.localizedDescription)"
                    self.isExporting = false
                }
            }
        }
    }

    // MARK: ARSessionDelegate

    nonisolated func session(_ session: ARSession, didUpdate frame: ARFrame) {
        // Tel niet elk frame (60 fps); eens per ~0,5 s is genoeg.
        guard Int(frame.timestamp * 2) != Int((frame.timestamp - 1.0 / 60.0) * 2) else { return }
        let meshes = frame.anchors.compactMap { $0 as? ARMeshAnchor }
        let faces = meshes.reduce(0) { $0 + $1.geometry.faces.count }
        let message: String
        switch frame.camera.trackingState {
        case .normal: message = ""
        case .notAvailable: message = "Tracking niet beschikbaar"
        case .limited(let reason):
            switch reason {
            case .excessiveMotion: message = "Beweeg langzamer"
            case .insufficientFeatures: message = "Te weinig detail, richt op iets anders"
            case .initializing, .relocalizing: message = "Even rustig rondkijken…"
            @unknown default: message = "Beperkte tracking"
            }
        }
        Task { @MainActor in
            self.meshCount = meshes.count
            self.faceCount = faces
            self.trackingMessage = message
        }
    }

    nonisolated func session(_ session: ARSession, didFailWithError error: Error) {
        Task { @MainActor in
            self.errorMessage = "AR-sessie fout: \(error.localizedDescription)"
            self.state = .idle
        }
    }
}
