import UIKit
import SceneKit

final class GameViewController: UIViewController, SCNSceneRendererDelegate {
    private let sceneView = SCNView()
    private let hudView = TouchControlsView()

    private let testRoom = TestRoomBuilder()
    private lazy var player = PlayerController(startPosition: SCNVector3(0, 1.1, 7.5))
    private let scaleGun = ScaleGun()

    private var lastUpdateTime: TimeInterval = 0

    override var supportedInterfaceOrientations: UIInterfaceOrientationMask {
        .landscape
    }

    override var prefersStatusBarHidden: Bool {
        true
    }

    override func viewDidLoad() {
        super.viewDidLoad()
        setupSceneView()
        setupHUD()
    }

    private func setupSceneView() {
        sceneView.frame = view.bounds
        sceneView.autoresizingMask = [.flexibleWidth, .flexibleHeight]
        sceneView.scene = testRoom.scene
        sceneView.delegate = self
        sceneView.isPlaying = true
        sceneView.preferredFramesPerSecond = 60
        sceneView.antialiasingMode = .multisampling2X

        testRoom.scene.rootNode.addChildNode(player.playerNode)
        player.cameraNode.addChildNode(scaleGun.gunNode)
        sceneView.pointOfView = player.cameraNode

        view.addSubview(sceneView)
    }

    private func setupHUD() {
        hudView.frame = view.bounds
        hudView.autoresizingMask = [.flexibleWidth, .flexibleHeight]
        view.addSubview(hudView)

        hudView.onMove = { [weak self] moveVec in
            self?.player.moveInput = moveVec
        }

        hudView.onLookDelta = { [weak self] dx, dy in
            self?.player.rotateCamera(deltaX: dx, deltaY: dy)
        }

        hudView.onJump = { [weak self] in
            guard let self = self else { return }
            self.player.jump(in: self.testRoom.scene)
        }

        hudView.onToggleMode = { [weak self] in
            guard let self = self else { return }
            self.scaleGun.toggleMode()
            self.hudView.modeButton.setTitle(self.scaleGun.mode.title, for: .normal)
            self.hudView.modeButton.backgroundColor = self.scaleGun.mode.color.withAlphaComponent(0.85)
        }

        hudView.onFire = { [weak self] in
            guard let self = self else { return }
            let message = self.scaleGun.fire(
                in: self.testRoom.scene,
                cameraNode: self.player.cameraNode,
                objectsByID: self.testRoom.objectsByID
            )
            self.hudView.statusBannerLabel.text = "  \(message)  "
        }

        hudView.onGrabStart = { [weak self] in
            guard let self = self else { return }
            if let message = self.scaleGun.tryGrab(
                in: self.testRoom.scene,
                cameraNode: self.player.cameraNode,
                objectsByID: self.testRoom.objectsByID
            ) {
                self.hudView.statusBannerLabel.text = "  \(message)  "
                self.hudView.grabButton.setTitle("ДЕРЖУ", for: .normal)
            }
        }

        hudView.onGrabEnd = { [weak self] in
            self?.scaleGun.releaseGrab()
            self?.hudView.grabButton.setTitle("ВЗЯТЬ", for: .normal)
        }

        hudView.onReset = { [weak self] in
            guard let self = self else { return }
            self.scaleGun.releaseGrab()
            self.testRoom.resetAll()
            self.player.reset(to: SCNVector3(0, 1.1, 7.5))
            self.hudView.statusBannerLabel.text = "  Комната сброшена  "
        }
    }

    func renderer(_ renderer: SCNSceneRenderer, updateAtTime time: TimeInterval) {
        if lastUpdateTime == 0 {
            lastUpdateTime = time
            return
        }
        let dt = Float(min(max(time - lastUpdateTime, 0.001), 0.05))
        lastUpdateTime = time

        let carriedMass = scaleGun.heldObject?.currentMass ?? 0
        player.update(dt: dt, carriedMass: carriedMass)
        scaleGun.update(dt: dt, cameraNode: player.cameraNode)
        testRoom.update(dt: dt, playerNode: player.playerNode, playerMass: player.playerMass)

        let aimResult = scaleGun.raycastTarget(
            in: testRoom.scene,
            cameraNode: player.cameraNode,
            objectsByID: testRoom.objectsByID,
            maxDistance: scaleGun.maxRayDistance
        )

        let plateMass = testRoom.currentPlateMass
        let threshold = testRoom.plateThresholdMass
        let doorOpened = testRoom.isDoorOpen
        let held = scaleGun.heldObject

        DispatchQueue.main.async { [weak self] in
            guard let self = self else { return }

            let doorState = doorOpened ? "ОТКРЫТА" : "ЗАКРЫТА"
            self.hudView.plateInfoLabel.text = String(format: "  Плита: %.0f / %.0f кг • Дверь: %@  ", plateMass, threshold, doorState)
            self.hudView.plateInfoLabel.textColor = doorOpened ? .systemGreen : UIColor(red: 0.75, green: 0.95, blue: 1.0, alpha: 1.0)

            if held == nil {
                self.hudView.grabButton.setTitle("ВЗЯТЬ", for: .normal)
            }

            if let obj = aimResult.object {
                if obj.isScalable {
                    self.hudView.crosshairView.backgroundColor = .cyan
                    self.hudView.targetLabel.text = "\(obj.displayName) • \(String(format: "%.2gx", obj.currentScale)) (\(obj.formatMass(obj.currentMass)))"
                } else {
                    self.hudView.crosshairView.backgroundColor = .systemRed
                    self.hudView.targetLabel.text = "\(obj.displayName) • Неизменяемый"
                }
            } else {
                self.hudView.crosshairView.backgroundColor = .white
                self.hudView.targetLabel.text = ""
            }
        }
    }
}
