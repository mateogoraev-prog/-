import SceneKit
import UIKit

final class ScaleGun {
    enum Mode {
        case enlarge
        case shrink

        var title: String {
            switch self {
            case .enlarge: return "+ УВЕЛИЧИТЬ"
            case .shrink: return "− УМЕНЬШИТЬ"
            }
        }

        var color: UIColor {
            switch self {
            case .enlarge: return UIColor(red: 0.15, green: 0.85, blue: 1.0, alpha: 1.0)
            case .shrink: return UIColor(red: 1.0, green: 0.58, blue: 0.12, alpha: 1.0)
            }
        }
    }

    private(set) var mode: Mode = .enlarge
    private(set) var heldObject: ScalableObject?

    let gunNode = SCNNode()
    private var coreMaterial = SCNMaterial()
    private var muzzleNode = SCNNode()

    // Максимальная масса для захвата на пружине (2x куб весит 80 кг — тяжело, но можно; 4x весит 640 кг — нельзя)
    let maxGrabMass: Float = 100.0
    let maxRayDistance: Float = 14.0
    let maxGrabDistance: Float = 4.2

    init() {
        buildViewModel()
        updateCoreVisuals()
    }

    private func buildViewModel() {
        // Корпус Масштабатора в правой руке игрока
        let bodyGeo = SCNBox(width: 0.11, height: 0.13, length: 0.42, chamferRadius: 0.02)
        let bodyMat = SCNMaterial()
        bodyMat.diffuse.contents = UIColor(white: 0.18, alpha: 1.0)
        bodyMat.metalness.contents = 0.7
        bodyGeo.materials = [bodyMat]
        let bodyNode = SCNNode(geometry: bodyGeo)
        gunNode.addChildNode(bodyNode)

        // Светящийся индикатор режима
        let coreGeo = SCNCylinder(radius: 0.038, height: 0.24)
        coreGeo.materials = [coreMaterial]
        let coreNode = SCNNode(geometry: coreGeo)
        coreNode.eulerAngles.x = .pi / 2
        coreNode.position = SCNVector3(0, 0.03, -0.04)
        gunNode.addChildNode(coreNode)

        // Дуло
        muzzleNode.position = SCNVector3(0, 0.02, -0.23)
        gunNode.addChildNode(muzzleNode)

        gunNode.position = SCNVector3(0.24, -0.22, -0.45)
    }

    func toggleMode() {
        mode = (mode == .enlarge) ? .shrink : .enlarge
        updateCoreVisuals()
    }

    private func updateCoreVisuals() {
        coreMaterial.diffuse.contents = mode.color
        coreMaterial.emission.contents = mode.color
    }

    func raycastTarget(
        in scene: SCNScene,
        cameraNode: SCNNode,
        objectsByID: [String: ScalableObject],
        maxDistance: Float
    ) -> (object: ScalableObject?, hitPoint: SCNVector3) {
        let worldTransform = cameraNode.presentation.worldTransform
        let origin = SCNVector3(worldTransform.m41, worldTransform.m42, worldTransform.m43)
        let forward = SCNVector3(-worldTransform.m31, -worldTransform.m32, -worldTransform.m33).normalized
        let end = origin + forward * maxDistance

        let options: [SCNPhysicsWorld.TestOption: Any] = [
            .searchMode: SCNPhysicsWorld.SearchMode.closest,
            .collisionBitMask: CollisionCategory.world | CollisionCategory.prop
        ]

        let hits = scene.physicsWorld.rayTestWithSegment(from: origin, to: end, options: options)
        guard let firstHit = hits.first else {
            return (nil, end)
        }

        let foundObj = findScalableObject(from: firstHit.node, objectsByID: objectsByID)
        return (foundObj, firstHit.worldCoordinates)
    }

    private func findScalableObject(from node: SCNNode, objectsByID: [String: ScalableObject]) -> ScalableObject? {
        var current: SCNNode? = node
        while let n = current {
            if let name = n.name, let obj = objectsByID[name] {
                return obj
            }
            current = n.parent
        }
        return nil
    }

    func fire(
        in scene: SCNScene,
        cameraNode: SCNNode,
        objectsByID: [String: ScalableObject]
    ) -> String {
        let result = raycastTarget(in: scene, cameraNode: cameraNode, objectsByID: objectsByID, maxDistance: maxRayDistance)
        spawnBeamEffect(in: scene, to: result.hitPoint)

        // Лёгкая отдача прибора
        let recoil = SCNAction.sequence([
            SCNAction.moveBy(x: 0, y: 0, z: 0.04, duration: 0.05),
            SCNAction.moveBy(x: 0, y: 0, z: -0.04, duration: 0.1)
        ])
        gunNode.runAction(recoil)

        guard let target = result.object else {
            return "Луч не попал в объект"
        }

        // Если объект сейчас в руках — сначала отпускаем, чтобы пересчитать физику без рывка
        if heldObject?.id == target.id {
            releaseGrab()
        }

        let outcome = target.stepScale(enlarge: mode == .enlarge)
        return outcome.message
    }

    private func spawnBeamEffect(in scene: SCNScene, to targetPoint: SCNVector3) {
        let startWorld = muzzleNode.presentation.worldPosition
        let diff = targetPoint - startWorld
        let distance = max(diff.length, 0.05)

        let beamGeo = SCNCylinder(radius: 0.015, height: CGFloat(distance))
        let beamMat = SCNMaterial()
        beamMat.diffuse.contents = mode.color
        beamMat.emission.contents = mode.color
        beamGeo.materials = [beamMat]

        let beamNode = SCNNode(geometry: beamGeo)
        beamNode.position = startWorld + diff * 0.5
        beamNode.look(at: targetPoint, up: SCNVector3(0, 1, 0), localFront: SCNVector3(0, 1, 0))
        scene.rootNode.addChildNode(beamNode)

        let fade = SCNAction.sequence([
            SCNAction.fadeOut(duration: 0.18),
            SCNAction.removeFromParentNode()
        ])
        beamNode.runAction(fade)
    }

    func tryGrab(
        in scene: SCNScene,
        cameraNode: SCNNode,
        objectsByID: [String: ScalableObject]
    ) -> String? {
        if heldObject != nil { return nil }

        let result = raycastTarget(in: scene, cameraNode: cameraNode, objectsByID: objectsByID, maxDistance: maxGrabDistance)
        guard let target = result.object else { return nil }

        if target.currentMass > maxGrabMass {
            return "Слишком тяжело для захвата (\(target.formatMass(target.currentMass)))"
        }

        heldObject = target
        target.node.physicsBody?.angularVelocity = SCNVector4Zero
        return "Захвачен: \(target.displayName) (\(target.formatMass(target.currentMass)))"
    }

    func releaseGrab() {
        heldObject = nil
    }

    func update(dt: Float, cameraNode: SCNNode) {
        guard let obj = heldObject, let body = obj.node.physicsBody else { return }

        if obj.currentMass > maxGrabMass {
            releaseGrab()
            return
        }

        let worldTransform = cameraNode.presentation.worldTransform
        let camPos = SCNVector3(worldTransform.m41, worldTransform.m42, worldTransform.m43)
        let forward = SCNVector3(-worldTransform.m31, -worldTransform.m32, -worldTransform.m33).normalized

        let holdDistance: Float = 1.9 + obj.currentScale * 0.55
        var targetPos = camPos + forward * holdDistance
        // Не даём точке удержания уйти ниже пола
        targetPos.y = max(targetPos.y, obj.halfHeight + 0.05)

        let currentPos = obj.node.presentation.position
        let displacement = targetPos - currentPos

        // Если предмет застрял и растянул пружину слишком далеко — отпускаем
        if displacement.length > 4.2 {
            releaseGrab()
            return
        }

        // Физика пружины с учётом массы: тяжёлые предметы (2x = 80 кг) ощущаются инертными и раскачиваются
        let massFactor = max(0.25, 1.0 - (obj.currentMass / 125.0))
        let springStiffness: Float = 14.0 * massFactor
        let damping: Float = 0.78

        let currentVel = body.velocity
        let desiredVel = displacement * springStiffness
        body.velocity = SCNVector3(
            currentVel.x * damping + desiredVel.x * (1.0 - damping),
            currentVel.y * damping + desiredVel.y * (1.0 - damping),
            currentVel.z * damping + desiredVel.z * (1.0 - damping)
        )
        // Плавное гашение вращения при переносе
        body.angularVelocity = SCNVector4(
            body.angularVelocity.x,
            body.angularVelocity.y,
            body.angularVelocity.z,
            body.angularVelocity.w * 0.85
        )
    }
}
