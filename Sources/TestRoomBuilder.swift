import SceneKit
import UIKit

final class TestRoomBuilder {
    let scene = SCNScene()
    private(set) var scalableObjects: [ScalableObject] = []
    private(set) var objectsByID: [String: ScalableObject] = [:]

    // Элементы головоломок тестовой комнаты
    private var plateTopNode = SCNNode()
    private var plateLightMaterial = SCNMaterial()
    private var doorNode = SCNNode()
    private var seesawPlankNode = SCNNode()

    let platePosition = SCNVector3(-2.6, 0.0, -2.0)
    let plateThresholdMass: Float = 50.0 // порог веса нажимной плиты: 50 кг
    private(set) var currentPlateMass: Float = 0.0
    private(set) var isDoorOpen: Bool = false

    init() {
        setupLighting()
        buildRoomGeometry()
        buildPressurePlateAndDoor()
        buildSeesawCounterweight()
        spawnTestObjects()
    }

    private func setupLighting() {
        scene.background.contents = UIColor(red: 0.07, green: 0.09, blue: 0.11, alpha: 1.0)

        let ambient = SCNNode()
        ambient.light = SCNLight()
        ambient.light?.type = .ambient
        ambient.light?.intensity = 380
        ambient.light?.color = UIColor(red: 0.85, green: 0.90, blue: 0.96, alpha: 1.0)
        scene.rootNode.addChildNode(ambient)

        let mainLight = SCNNode()
        mainLight.light = SCNLight()
        mainLight.light?.type = .omni
        mainLight.light?.intensity = 1100
        mainLight.light?.attenuationEndDistance = 28
        mainLight.light?.color = UIColor(red: 0.92, green: 0.96, blue: 1.0, alpha: 1.0)
        mainLight.position = SCNVector3(0, 5.2, 2.0)
        scene.rootNode.addChildNode(mainLight)

        let exitLight = SCNNode()
        exitLight.light = SCNLight()
        exitLight.light?.type = .omni
        exitLight.light?.intensity = 850
        exitLight.light?.color = UIColor(red: 0.35, green: 1.0, blue: 0.65, alpha: 1.0)
        exitLight.position = SCNVector3(0, 4.0, -8.5)
        scene.rootNode.addChildNode(exitLight)
    }

    private func buildRoomGeometry() {
        let floorColor = UIColor(red: 0.20, green: 0.22, blue: 0.25, alpha: 1.0)
        let wallColor = UIColor(red: 0.76, green: 0.79, blue: 0.82, alpha: 1.0)
        let trimColor = UIColor(red: 0.14, green: 0.16, blue: 0.19, alpha: 1.0)

        // Пол (16 x 22 метра)
        addStaticBox(size: SCNVector3(16, 0.5, 22), position: SCNVector3(0, -0.25, -1), color: floorColor)
        // Потолок
        addStaticBox(size: SCNVector3(16, 0.5, 22), position: SCNVector3(0, 6.25, -1), color: trimColor)

        // Внешние стены
        addStaticBox(size: SCNVector3(0.5, 6, 22), position: SCNVector3(-8.25, 3, -1), color: wallColor)
        addStaticBox(size: SCNVector3(0.5, 6, 22), position: SCNVector3(8.25, 3, -1), color: wallColor)
        addStaticBox(size: SCNVector3(16, 6, 0.5), position: SCNVector3(0, 3, 10.25), color: wallColor)
        addStaticBox(size: SCNVector3(16, 6, 0.5), position: SCNVector3(0, 3, -12.25), color: wallColor)

        // Перегородка с проёмом для двери на Z = -5.5
        addStaticBox(size: SCNVector3(6.7, 6, 0.5), position: SCNVector3(-4.65, 3, -5.5), color: trimColor)
        addStaticBox(size: SCNVector3(6.7, 6, 0.5), position: SCNVector3(4.65, 3, -5.5), color: trimColor)
        addStaticBox(size: SCNVector3(2.6, 2.8, 0.5), position: SCNVector3(0, 4.6, -5.5), color: trimColor)

        // Финишный пьедестал за дверью
        addStaticBox(
            size: SCNVector3(2.4, 0.15, 2.4),
            position: SCNVector3(0, 0.075, -9.0),
            color: UIColor(red: 0.15, green: 0.75, blue: 0.45, alpha: 1.0)
        )
    }

    private func buildPressurePlateAndDoor() {
        // Рамка нажимной плиты
        addStaticBox(
            size: SCNVector3(2.4, 0.06, 2.4),
            position: SCNVector3(platePosition.x, 0.03, platePosition.z),
            color: UIColor(white: 0.15, alpha: 1.0)
        )

        // Подвижная верхняя площадка плиты
        let topGeo = SCNBox(width: 2.1, height: 0.06, length: 2.1, chamferRadius: 0.01)
        plateLightMaterial.diffuse.contents = UIColor.systemRed
        plateLightMaterial.emission.contents = UIColor.systemRed.withAlphaComponent(0.5)
        topGeo.materials = [plateLightMaterial]

        plateTopNode = SCNNode(geometry: topGeo)
        plateTopNode.position = SCNVector3(platePosition.x, 0.07, platePosition.z)
        scene.rootNode.addChildNode(plateTopNode)

        // Индикаторная линия от плиты к двери
        addStaticBox(
            size: SCNVector3(0.14, 0.02, 3.5),
            position: SCNVector3(platePosition.x, 0.01, -3.75),
            color: UIColor.cyan.withAlphaComponent(0.6)
        )

        // Дверь (открывается вверх при достижении порога веса 50 кг)
        let doorGeo = SCNBox(width: 2.55, height: 3.15, length: 0.3, chamferRadius: 0.02)
        let doorMat = SCNMaterial()
        doorMat.diffuse.contents = UIColor(red: 0.24, green: 0.29, blue: 0.35, alpha: 1.0)
        doorMat.metalness.contents = 0.8
        doorGeo.materials = [doorMat]

        doorNode = SCNNode(geometry: doorGeo)
        doorNode.position = SCNVector3(0, 1.58, -5.5)

        let doorBody = SCNPhysicsBody(type: .kinematic, shape: SCNPhysicsShape(geometry: doorGeo, options: nil))
        doorBody.categoryBitMask = CollisionCategory.world
        doorBody.collisionBitMask = CollisionCategory.player | CollisionCategory.prop
        doorNode.physicsBody = doorBody

        scene.rootNode.addChildNode(doorNode)
    }

    private func buildSeesawCounterweight() {
        let pivotPos = SCNVector3(4.0, 0.65, -0.5)

        // Опора качелей
        let fulcrumGeo = SCNBox(width: 1.6, height: 1.3, length: 0.5, chamferRadius: 0.02)
        let fulcrumMat = SCNMaterial()
        fulcrumMat.diffuse.contents = UIColor(white: 0.22, alpha: 1.0)
        fulcrumGeo.materials = [fulcrumMat]

        let fulcrumNode = SCNNode(geometry: fulcrumGeo)
        fulcrumNode.position = pivotPos
        let fulcrumBody = SCNPhysicsBody(type: .static, shape: SCNPhysicsShape(geometry: fulcrumGeo, options: nil))
        fulcrumBody.categoryBitMask = CollisionCategory.world
        fulcrumBody.collisionBitMask = CollisionCategory.player | CollisionCategory.prop
        fulcrumNode.physicsBody = fulcrumBody
        scene.rootNode.addChildNode(fulcrumNode)

        // Доска качелей-противовеса (длина 5.2м вдоль Z)
        let plankGeo = SCNBox(width: 1.45, height: 0.16, length: 5.2, chamferRadius: 0.02)
        let plankMat = SCNMaterial()
        plankMat.diffuse.contents = UIColor(red: 0.88, green: 0.62, blue: 0.22, alpha: 1.0)
        plankGeo.materials = [plankMat]

        seesawPlankNode = SCNNode(geometry: plankGeo)
        seesawPlankNode.position = SCNVector3(pivotPos.x, pivotPos.y + 0.76, pivotPos.z)

        let plankBody = SCNPhysicsBody(type: .dynamic, shape: SCNPhysicsShape(geometry: plankGeo, options: nil))
        plankBody.mass = 45.0
        plankBody.friction = 0.85
        plankBody.restitution = 0.0
        plankBody.damping = 0.25
        plankBody.angularDamping = 0.45
        plankBody.allowsResting = false
        plankBody.categoryBitMask = CollisionCategory.world
        plankBody.collisionBitMask = CollisionCategory.player | CollisionCategory.prop
        seesawPlankNode.physicsBody = plankBody
        scene.rootNode.addChildNode(seesawPlankNode)

        // Шарнир качелей (ось вращения X)
        let hinge = SCNPhysicsHingeJoint(
            bodyA: plankBody,
            axisA: SCNVector3(1, 0, 0),
            anchorA: SCNVector3(0, 0, 0),
            bodyB: fulcrumBody,
            axisB: SCNVector3(1, 0, 0),
            anchorB: SCNVector3(0, 0.76, 0)
        )
        scene.physicsWorld.addBehavior(hinge)

        // Высокая платформа рядом с дальним концом качелей (куда можно забраться, наклонив качели)
        addStaticBox(
            size: SCNVector3(2.2, 2.3, 2.2),
            position: SCNVector3(4.0, 1.15, -4.1),
            color: UIColor(red: 0.32, green: 0.38, blue: 0.46, alpha: 1.0)
        )
    }

    private func spawnTestObjects() {
        // 1. Основной тестовый куб (1x = 10 кг; при увеличении до 2x = 80 кг -> открывает плиту 50 кг!)
        let mainCube = ScalableObject(
            id: "cube_alpha",
            displayName: "Куб Альфа",
            position: SCNVector3(-2.6, 0.6, 3.0),
            baseSize: SCNVector3(1.0, 1.0, 1.0),
            baseMass: 10.0,
            isScalable: true,
            color: UIColor(red: 0.22, green: 0.62, blue: 0.88, alpha: 1.0)
        )
        registerObject(mainCube)

        // 2. Второй куб возле качелей-противовеса
        let seesawCube = ScalableObject(
            id: "cube_beta",
            displayName: "Куб Бета",
            position: SCNVector3(2.2, 0.6, 2.5),
            baseSize: SCNVector3(1.0, 1.0, 1.0),
            baseMass: 10.0,
            isScalable: true,
            color: UIColor(red: 0.25, green: 0.78, blue: 0.72, alpha: 1.0)
        )
        registerObject(seesawCube)

        // 3. Неизменяемый блок (для проверки запрета масштабирования)
        let fixedBlock = ScalableObject(
            id: "block_fixed",
            displayName: "Монолит",
            position: SCNVector3(-6.0, 0.6, 2.0),
            baseSize: SCNVector3(1.1, 1.1, 1.1),
            baseMass: 150.0,
            isScalable: false,
            color: UIColor(red: 0.45, green: 0.20, blue: 0.22, alpha: 1.0)
        )
        registerObject(fixedBlock)
    }

    private func registerObject(_ obj: ScalableObject) {
        scalableObjects.append(obj)
        objectsByID[obj.id] = obj
        scene.rootNode.addChildNode(obj.node)
    }

    @discardableResult
    private func addStaticBox(size: SCNVector3, position: SCNVector3, color: UIColor) -> SCNNode {
        let geo = SCNBox(
            width: CGFloat(size.x),
            height: CGFloat(size.y),
            length: CGFloat(size.z),
            chamferRadius: 0.01
        )
        let mat = SCNMaterial()
        mat.diffuse.contents = color
        mat.roughness.contents = 0.7
        geo.materials = [mat]

        let node = SCNNode(geometry: geo)
        node.position = position

        let body = SCNPhysicsBody(type: .static, shape: SCNPhysicsShape(geometry: geo, options: nil))
        body.friction = 0.8
        body.restitution = 0.0
        body.categoryBitMask = CollisionCategory.world
        body.collisionBitMask = CollisionCategory.player | CollisionCategory.prop
        node.physicsBody = body

        scene.rootNode.addChildNode(node)
        return node
    }

    func update(dt: Float, playerNode: SCNNode, playerMass: Float) {
        var totalWeight: Float = 0.0
        let plateHalfExtent: Float = 1.25

        // Суммируем массу всех объектов на нажимной плите
        for obj in scalableObjects {
            let pos = obj.node.presentation.position
            let dx = abs(pos.x - platePosition.x)
            let dz = abs(pos.z - platePosition.z)
            let bottomY = pos.y - obj.halfHeight

            if dx <= plateHalfExtent && dz <= plateHalfExtent && bottomY <= 0.35 {
                totalWeight += obj.currentMass
            }
        }

        // Учитываем вес самого игрока, если он стоит на плите
        let pPos = playerNode.presentation.position
        if abs(pPos.x - platePosition.x) <= 1.1 &&
            abs(pPos.z - platePosition.z) <= 1.1 &&
            (pPos.y - 0.875) <= 0.35 {
            totalWeight += playerMass
        }

        currentPlateMass = totalWeight
        isDoorOpen = totalWeight >= plateThresholdMass

        // Визуал плиты
        let targetPlateY: Float = isDoorOpen ? 0.035 : 0.07
        plateTopNode.position.y += (targetPlateY - plateTopNode.position.y) * min(1.0, dt * 10.0)
        let activeColor = isDoorOpen ? UIColor.systemGreen : UIColor.systemRed
        plateLightMaterial.diffuse.contents = activeColor
        plateLightMaterial.emission.contents = activeColor.withAlphaComponent(0.55)

        // Плавное открытие/закрытие двери
        let targetDoorY: Float = isDoorOpen ? 4.55 : 1.58
        doorNode.position.y += (targetDoorY - doorNode.position.y) * min(1.0, dt * 4.5)
    }

    func resetAll() {
        for obj in scalableObjects {
            obj.reset()
        }
        seesawPlankNode.position = SCNVector3(4.0, 1.41, -0.5)
        seesawPlankNode.eulerAngles = SCNVector3Zero
        seesawPlankNode.physicsBody?.velocity = SCNVector3Zero
        seesawPlankNode.physicsBody?.angularVelocity = SCNVector4Zero
        seesawPlankNode.physicsBody?.resetTransform()
    }
}
