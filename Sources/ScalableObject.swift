import SceneKit
import UIKit

final class ScalableObject {
    let id: String
    let displayName: String
    let node: SCNNode
    let baseSize: SCNVector3
    let baseMass: Float
    let isScalable: Bool

    // Ступени масштаба: 0.25x, 0.5x, 1x, 2x, 4x
    static let scaleSteps: [Float] = [0.25, 0.5, 1.0, 2.0, 4.0]
    private(set) var stepIndex: Int = 2 // по умолчанию 1.0x

    var currentScale: Float {
        ScalableObject.scaleSteps[stepIndex]
    }

    var currentMass: Float {
        // Масса пропорциональна объёму (масштаб в кубе)
        baseMass * pow(currentScale, 3)
    }

    var halfHeight: Float {
        (baseSize.y * currentScale) * 0.5
    }

    private let initialPosition: SCNVector3
    private let initialStepIndex: Int

    init(
        id: String,
        displayName: String,
        position: SCNVector3,
        baseSize: SCNVector3,
        baseMass: Float,
        isScalable: Bool,
        color: UIColor,
        initialStepIndex: Int = 2
    ) {
        self.id = id
        self.displayName = displayName
        self.baseSize = baseSize
        self.baseMass = baseMass
        self.isScalable = isScalable
        self.initialPosition = position
        self.initialStepIndex = initialStepIndex
        self.stepIndex = initialStepIndex

        let box = SCNBox(
            width: CGFloat(baseSize.x),
            height: CGFloat(baseSize.y),
            length: CGFloat(baseSize.z),
            chamferRadius: 0.03
        )
        let material = SCNMaterial()
        material.diffuse.contents = color
        material.roughness.contents = 0.45
        material.metalness.contents = isScalable ? 0.15 : 0.65
        box.materials = [material]

        let node = SCNNode(geometry: box)
        node.name = id
        node.position = position
        self.node = node

        // Декоративная рамка на гранях для читаемости масштаба
        addFrameAccent(to: node, size: baseSize, accentColor: isScalable ? UIColor.cyan : UIColor.systemRed)

        applyScalePhysics(oldScale: 1.0, newScale: currentScale, adjustHeight: false)
    }

    private func addFrameAccent(to parent: SCNNode, size: SCNVector3, accentColor: UIColor) {
        let strip = SCNBox(
            width: CGFloat(size.x * 1.01),
            height: CGFloat(size.y * 0.12),
            length: CGFloat(size.z * 1.01),
            chamferRadius: 0.005
        )
        let mat = SCNMaterial()
        mat.diffuse.contents = accentColor
        mat.emission.contents = accentColor.withAlphaComponent(0.35)
        strip.materials = [mat]

        let stripNode = SCNNode(geometry: strip)
        parent.addChildNode(stripNode)
    }

    @discardableResult
    func stepScale(enlarge: Bool) -> (changed: Bool, message: String) {
        guard isScalable else {
            return (false, "Объект «\(displayName)» неизменяемый")
        }

        let targetIndex = enlarge ? stepIndex + 1 : stepIndex - 1
        guard targetIndex >= 0 && targetIndex < ScalableObject.scaleSteps.count else {
            let limitText = enlarge ? "Максимальный размер (4.0x)" : "Минимальный размер (0.25x)"
            return (false, limitText)
        }

        let oldScale = currentScale
        stepIndex = targetIndex
        let newScale = currentScale

        applyScalePhysics(oldScale: oldScale, newScale: newScale, adjustHeight: true)

        let massText = formatMass(currentMass)
        return (true, "\(displayName): \(String(format: "%.2gx", newScale)) • \(massText)")
    }

    private func applyScalePhysics(oldScale: Float, newScale: Float, adjustHeight: Bool) {
        if adjustHeight && newScale > oldScale {
            let oldH = baseSize.y * oldScale
            let newH = baseSize.y * newScale
            node.position.y += (newH - oldH) * 0.55
        }

        node.scale = SCNVector3(newScale, newScale, newScale)

        let scaledBox = SCNBox(
            width: CGFloat(baseSize.x * newScale),
            height: CGFloat(baseSize.y * newScale),
            length: CGFloat(baseSize.z * newScale),
            chamferRadius: 0.02
        )
        let shape = SCNPhysicsShape(geometry: scaledBox, options: nil)
        let body = SCNPhysicsBody(type: .dynamic, shape: shape)
        body.mass = CGFloat(currentMass)
        body.friction = 0.75
        body.restitution = 0.05
        body.damping = 0.12
        body.angularDamping = 0.25
        body.allowsResting = false
        body.categoryBitMask = CollisionCategory.prop
        body.collisionBitMask = CollisionCategory.world | CollisionCategory.player | CollisionCategory.prop

        let previousVelocity = node.physicsBody?.velocity ?? SCNVector3Zero
        node.physicsBody = body
        node.physicsBody?.velocity = previousVelocity
        node.physicsBody?.resetTransform()
    }

    func reset() {
        stepIndex = initialStepIndex
        node.position = initialPosition
        node.eulerAngles = SCNVector3Zero
        applyScalePhysics(oldScale: 1.0, newScale: currentScale, adjustHeight: false)
        node.physicsBody?.velocity = SCNVector3Zero
        node.physicsBody?.angularVelocity = SCNVector4Zero
    }

    func formatMass(_ mass: Float) -> String {
        if mass < 1.0 {
            return String(format: "%.2f кг", mass)
        } else {
            return String(format: "%.0f кг", mass)
        }
    }
}
