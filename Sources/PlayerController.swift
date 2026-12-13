import SceneKit
import UIKit

final class PlayerController {
    let playerNode = SCNNode()
    let yawNode = SCNNode()
    let cameraNode = SCNNode()

    var moveInput: CGPoint = .zero // x: влево/вправо (-1...1), y: вперёд/назад (-1...1)
    private var yaw: Float = 0.0
    private var pitch: Float = 0.0

    let baseMoveSpeed: Float = 5.2
    let jumpImpulse: Float = 6.3
    let playerMass: Float = 55.0

    init(startPosition: SCNVector3) {
        playerNode.position = startPosition
        playerNode.name = "Player"

        let capsule = SCNCapsule(capRadius: 0.35, height: 1.75)
        let shape = SCNPhysicsShape(geometry: capsule, options: nil)
        let body = SCNPhysicsBody(type: .dynamic, shape: shape)
        body.mass = CGFloat(playerMass)
        body.angularVelocityFactor = SCNVector3Zero // капсула игрока никогда не заваливается на бок
        body.friction = 0.0
        body.restitution = 0.0
        body.damping = 0.0
        body.allowsResting = false
        body.categoryBitMask = CollisionCategory.player
        body.collisionBitMask = CollisionCategory.world | CollisionCategory.prop
        playerNode.physicsBody = body

        yawNode.position = SCNVector3(0, 0.62, 0) // высота глаз Лёвы
        playerNode.addChildNode(yawNode)

        let camera = SCNCamera()
        camera.fieldOfView = 72
        camera.zNear = 0.08
        camera.zFar = 120.0
        cameraNode.camera = camera
        yawNode.addChildNode(cameraNode)
    }

    func rotateCamera(deltaX: Float, deltaY: Float, sensitivity: Float = 0.0055) {
        yaw -= deltaX * sensitivity
        pitch -= deltaY * sensitivity
        let maxPitch: Float = 1.32 // ~75 градусов вверх/вниз
        pitch = max(-maxPitch, min(maxPitch, pitch))

        yawNode.eulerAngles.y = yaw
        cameraNode.eulerAngles.x = pitch
    }

    func jump(in scene: SCNScene) {
        guard let body = playerNode.physicsBody else { return }
        if isGrounded(in: scene) {
            var vel = body.velocity
            vel.y = jumpImpulse
            body.velocity = vel
        }
    }

    private func isGrounded(in scene: SCNScene) -> Bool {
        let pos = playerNode.presentation.position
        let from = SCNVector3(pos.x, pos.y - 0.5, pos.z)
        let to = SCNVector3(pos.x, pos.y - 0.98, pos.z)

        let options: [SCNPhysicsWorld.TestOption: Any] = [
            .searchMode: SCNPhysicsWorld.SearchMode.closest,
            .collisionBitMask: CollisionCategory.world | CollisionCategory.prop
        ]
        let hits = scene.physicsWorld.rayTestWithSegment(from: from, to: to, options: options)
        return !hits.isEmpty
    }

    func update(dt: Float, carriedMass: Float) {
        guard let body = playerNode.physicsBody else { return }

        // Тяжёлые предметы замедляют ходьбу игрока (как указано в разделе 6)
        let weightPenalty = max(0.45, 1.0 - (carriedMass / 160.0))
        let speed = baseMoveSpeed * weightPenalty

        let forward = SCNVector3(-sin(yaw), 0, -cos(yaw))
        let right = SCNVector3(cos(yaw), 0, -sin(yaw))

        let inputX = Float(moveInput.x)
        let inputY = Float(moveInput.y)

        var wishDir = right * inputX + forward * inputY
        if wishDir.length > 1.0 {
            wishDir = wishDir.normalized
        }

        let currentVel = body.velocity
        body.velocity = SCNVector3(
            wishDir.x * speed,
            currentVel.y,
            wishDir.z * speed
        )
    }

    func reset(to position: SCNVector3) {
        playerNode.position = position
        yaw = 0
        pitch = 0
        yawNode.eulerAngles.y = 0
        cameraNode.eulerAngles.x = 0
        playerNode.physicsBody?.velocity = SCNVector3Zero
        playerNode.physicsBody?.resetTransform()
    }
}
