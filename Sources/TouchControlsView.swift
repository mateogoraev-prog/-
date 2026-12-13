import UIKit

final class VirtualJoystickView: UIView {
    var onMoveChanged: ((CGPoint) -> Void)?

    private let baseView = UIView()
    private let knobView = UIView()
    private var trackingTouch: UITouch?
    private let maxRadius: CGFloat = 48.0

    override init(frame: CGRect) {
        super.init(frame: frame)
        setupUI()
    }

    required init?(coder: NSCoder) {
        super.init(coder: coder)
        setupUI()
    }

    private func setupUI() {
        backgroundColor = .clear

        baseView.frame = CGRect(x: 0, y: 0, width: 120, height: 120)
        baseView.backgroundColor = UIColor.white.withAlphaComponent(0.12)
        baseView.layer.cornerRadius = 60
        baseView.layer.borderWidth = 2
        baseView.layer.borderColor = UIColor.white.withAlphaComponent(0.32).cgColor
        baseView.isUserInteractionEnabled = false
        addSubview(baseView)

        knobView.frame = CGRect(x: 0, y: 0, width: 48, height: 48)
        knobView.backgroundColor = UIColor.cyan.withAlphaComponent(0.65)
        knobView.layer.cornerRadius = 24
        knobView.isUserInteractionEnabled = false
        addSubview(knobView)
    }

    override func layoutSubviews() {
        super.layoutSubviews()
        let centerPoint = CGPoint(x: bounds.midX, y: bounds.midY)
        baseView.center = centerPoint
        if trackingTouch == nil {
            knobView.center = centerPoint
        }
    }

    override func touchesBegan(_ touches: Set<UITouch>, with event: UIEvent?) {
        guard trackingTouch == nil, let touch = touches.first else { return }
        trackingTouch = touch
        updateKnob(with: touch)
    }

    override func touchesMoved(_ touches: Set<UITouch>, with event: UIEvent?) {
        guard let touch = trackingTouch, touches.contains(touch) else { return }
        updateKnob(with: touch)
    }

    override func touchesEnded(_ touches: Set<UITouch>, with event: UIEvent?) {
        guard let touch = trackingTouch, touches.contains(touch) else { return }
        resetStick()
    }

    override func touchesCancelled(_ touches: Set<UITouch>, with event: UIEvent?) {
        guard let touch = trackingTouch, touches.contains(touch) else { return }
        resetStick()
    }

    private func updateKnob(with touch: UITouch) {
        let centerPoint = CGPoint(x: bounds.midX, y: bounds.midY)
        let loc = touch.location(in: self)
        var dx = loc.x - centerPoint.x
        var dy = loc.y - centerPoint.y
        let dist = hypot(dx, dy)

        if dist > maxRadius {
            dx = (dx / dist) * maxRadius
            dy = (dy / dist) * maxRadius
        }

        knobView.center = CGPoint(x: centerPoint.x + dx, y: centerPoint.y + dy)
        // В UIKit Y направлен вниз, поэтому для движения вперёд инвертируем dy
        onMoveChanged?(CGPoint(x: dx / maxRadius, y: -dy / maxRadius))
    }

    private func resetStick() {
        trackingTouch = nil
        knobView.center = CGPoint(x: bounds.midX, y: bounds.midY)
        onMoveChanged?(.zero)
    }
}

final class TouchControlsView: UIView {
    var onMove: ((CGPoint) -> Void)?
    var onLookDelta: ((Float, Float) -> Void)?
    var onJump: (() -> Void)?
    var onFire: (() -> Void)?
    var onToggleMode: (() -> Void)?
    var onGrabStart: (() -> Void)?
    var onGrabEnd: (() -> Void)?
    var onReset: (() -> Void)?

    let joystick = VirtualJoystickView()
    let modeButton = UIButton(type: .system)
    let fireButton = UIButton(type: .system)
    let grabButton = UIButton(type: .system)
    let jumpButton = UIButton(type: .system)
    let resetButton = UIButton(type: .system)

    let crosshairView = UIView()
    let targetLabel = UILabel()
    let statusBannerLabel = UILabel()
    let plateInfoLabel = UILabel()

    private var lookTouch: UITouch?
    private var lastLookPoint: CGPoint = .zero

    override init(frame: CGRect) {
        super.init(frame: frame)
        isMultipleTouchEnabled = true
        backgroundColor = .clear
        setupControls()
    }

    required init?(coder: NSCoder) {
        super.init(coder: coder)
        isMultipleTouchEnabled = true
        backgroundColor = .clear
        setupControls()
    }

    private func setupControls() {
        // Левый джойстик
        joystick.translatesAutoresizingMaskIntoConstraints = false
        joystick.onMoveChanged = { [weak self] vec in
            self?.onMove?(vec)
        }
        addSubview(joystick)

        // Прицел по центру экрана
        crosshairView.translatesAutoresizingMaskIntoConstraints = false
        crosshairView.backgroundColor = .white
        crosshairView.layer.cornerRadius = 4
        crosshairView.layer.borderWidth = 1.5
        crosshairView.layer.borderColor = UIColor.black.cgColor
        crosshairView.isUserInteractionEnabled = false
        addSubview(crosshairView)

        // Подпись объекта в прицеле
        targetLabel.translatesAutoresizingMaskIntoConstraints = false
        targetLabel.font = .monospacedSystemFont(ofSize: 13, weight: .semibold)
        targetLabel.textColor = .white
        targetLabel.textAlignment = .center
        targetLabel.shadowColor = .black
        targetLabel.shadowOffset = CGSize(width: 1, height: 1)
        targetLabel.isUserInteractionEnabled = false
        addSubview(targetLabel)

        // Верхняя строка состояния (вес плиты и сообщения Масштабатора)
        plateInfoLabel.translatesAutoresizingMaskIntoConstraints = false
        plateInfoLabel.font = .monospacedSystemFont(ofSize: 14, weight: .bold)
        plateInfoLabel.textColor = UIColor(red: 0.75, green: 0.95, blue: 1.0, alpha: 1.0)
        plateInfoLabel.backgroundColor = UIColor.black.withAlphaComponent(0.45)
        plateInfoLabel.layer.cornerRadius = 8
        plateInfoLabel.clipsToBounds = true
        plateInfoLabel.textAlignment = .center
        plateInfoLabel.text = "  Плита: 0 / 50 кг  "
        addSubview(plateInfoLabel)

        statusBannerLabel.translatesAutoresizingMaskIntoConstraints = false
        statusBannerLabel.font = .systemFont(ofSize: 14, weight: .semibold)
        statusBannerLabel.textColor = .white
        statusBannerLabel.backgroundColor = UIColor.black.withAlphaComponent(0.55)
        statusBannerLabel.layer.cornerRadius = 8
        statusBannerLabel.clipsToBounds = true
        statusBannerLabel.textAlignment = .center
        statusBannerLabel.text = "  Тестовая комната: увеличь куб до 2x (80 кг) и поставь на плиту  "
        addSubview(statusBannerLabel)

        // Кнопка сброса комнаты
        configureActionButton(resetButton, title: "СБРОС", bg: UIColor.darkGray.withAlphaComponent(0.75), fontSize: 12)
        resetButton.addTarget(self, action: #selector(handleReset), for: .touchUpInside)
        addSubview(resetButton)

        // Кнопки справа: Режим, Луч, Захват, Прыжок
        configureActionButton(modeButton, title: "+ УВЕЛИЧИТЬ", bg: UIColor(red: 0.1, green: 0.65, blue: 0.85, alpha: 0.85), fontSize: 13)
        modeButton.addTarget(self, action: #selector(handleToggleMode), for: .touchUpInside)
        addSubview(modeButton)

        configureActionButton(fireButton, title: "ЛУЧ", bg: UIColor.systemBlue.withAlphaComponent(0.85), fontSize: 16)
        fireButton.addTarget(self, action: #selector(handleFire), for: .touchUpInside)
        addSubview(fireButton)

        configureActionButton(grabButton, title: "ВЗЯТЬ", bg: UIColor.systemTeal.withAlphaComponent(0.82), fontSize: 14)
        grabButton.addTarget(self, action: #selector(handleGrabDown), for: .touchDown)
        grabButton.addTarget(self, action: #selector(handleGrabUp), for: [.touchUpInside, .touchUpOutside, .touchCancel])
        addSubview(grabButton)

        configureActionButton(jumpButton, title: "ПРЫЖОК", bg: UIColor.white.withAlphaComponent(0.25), fontSize: 14)
        jumpButton.addTarget(self, action: #selector(handleJump), for: .touchDown)
        addSubview(jumpButton)

        NSLayoutConstraint.activate([
            joystick.leadingAnchor.constraint(equalTo: safeAreaLayoutGuide.leadingAnchor, constant: 24),
            joystick.bottomAnchor.constraint(equalTo: safeAreaLayoutGuide.bottomAnchor, constant: -24),
            joystick.widthAnchor.constraint(equalToConstant: 140),
            joystick.heightAnchor.constraint(equalToConstant: 140),

            crosshairView.centerXAnchor.constraint(equalTo: centerXAnchor),
            crosshairView.centerYAnchor.constraint(equalTo: centerYAnchor),
            crosshairView.widthAnchor.constraint(equalToConstant: 8),
            crosshairView.heightAnchor.constraint(equalToConstant: 8),

            targetLabel.centerXAnchor.constraint(equalTo: centerXAnchor),
            targetLabel.topAnchor.constraint(equalTo: crosshairView.bottomAnchor, constant: 10),

            plateInfoLabel.topAnchor.constraint(equalTo: safeAreaLayoutGuide.topAnchor, constant: 12),
            plateInfoLabel.leadingAnchor.constraint(equalTo: safeAreaLayoutGuide.leadingAnchor, constant: 16),
            plateInfoLabel.heightAnchor.constraint(equalToConstant: 32),

            statusBannerLabel.topAnchor.constraint(equalTo: safeAreaLayoutGuide.topAnchor, constant: 12),
            statusBannerLabel.centerXAnchor.constraint(equalTo: centerXAnchor),
            statusBannerLabel.heightAnchor.constraint(equalToConstant: 32),

            resetButton.topAnchor.constraint(equalTo: safeAreaLayoutGuide.topAnchor, constant: 12),
            resetButton.trailingAnchor.constraint(equalTo: safeAreaLayoutGuide.trailingAnchor, constant: -16),
            resetButton.widthAnchor.constraint(equalToConstant: 74),
            resetButton.heightAnchor.constraint(equalToConstant: 32),

            fireButton.trailingAnchor.constraint(equalTo: safeAreaLayoutGuide.trailingAnchor, constant: -26),
            fireButton.bottomAnchor.constraint(equalTo: safeAreaLayoutGuide.bottomAnchor, constant: -26),
            fireButton.widthAnchor.constraint(equalToConstant: 78),
            fireButton.heightAnchor.constraint(equalToConstant: 78),

            modeButton.trailingAnchor.constraint(equalTo: fireButton.trailingAnchor),
            modeButton.bottomAnchor.constraint(equalTo: fireButton.topAnchor, constant: -14),
            modeButton.widthAnchor.constraint(equalToConstant: 126),
            modeButton.heightAnchor.constraint(equalToConstant: 42),

            grabButton.trailingAnchor.constraint(equalTo: fireButton.leadingAnchor, constant: -16),
            grabButton.bottomAnchor.constraint(equalTo: fireButton.bottomAnchor),
            grabButton.widthAnchor.constraint(equalToConstant: 74),
            grabButton.heightAnchor.constraint(equalToConstant: 64),

            jumpButton.trailingAnchor.constraint(equalTo: grabButton.leadingAnchor, constant: -14),
            jumpButton.bottomAnchor.constraint(equalTo: fireButton.bottomAnchor),
            jumpButton.widthAnchor.constraint(equalToConstant: 78),
            jumpButton.heightAnchor.constraint(equalToConstant: 56)
        ])
    }

    private func configureActionButton(_ button: UIButton, title: String, bg: UIColor, fontSize: CGFloat) {
        button.translatesAutoresizingMaskIntoConstraints = false
        button.setTitle(title, for: .normal)
        button.setTitleColor(.white, for: .normal)
        button.titleLabel?.font = .systemFont(ofSize: fontSize, weight: .bold)
        button.backgroundColor = bg
        button.layer.cornerRadius = 16
        button.layer.borderWidth = 1.5
        button.layer.borderColor = UIColor.white.withAlphaComponent(0.35).cgColor
    }

    // Свайп по правой половине экрана для поворота камеры
    override func touchesBegan(_ touches: Set<UITouch>, with event: UIEvent?) {
        for touch in touches {
            let point = touch.location(in: self)
            if lookTouch == nil && point.x >= bounds.midX * 0.75 {
                lookTouch = touch
                lastLookPoint = point
                break
            }
        }
    }

    override func touchesMoved(_ touches: Set<UITouch>, with event: UIEvent?) {
        guard let touch = lookTouch, touches.contains(touch) else { return }
        let current = touch.location(in: self)
        let dx = Float(current.x - lastLookPoint.x)
        let dy = Float(current.y - lastLookPoint.y)
        lastLookPoint = current
        onLookDelta?(dx, dy)
    }

    override func touchesEnded(_ touches: Set<UITouch>, with event: UIEvent?) {
        if let touch = lookTouch, touches.contains(touch) {
            lookTouch = nil
        }
    }

    override func touchesCancelled(_ touches: Set<UITouch>, with event: UIEvent?) {
        if let touch = lookTouch, touches.contains(touch) {
            lookTouch = nil
        }
    }

    @objc private func handleFire() { onFire?() }
    @objc private func handleToggleMode() { onToggleMode?() }
    @objc private func handleGrabDown() { onGrabStart?() }
    @objc private func handleGrabUp() { onGrabEnd?() }
    @objc private func handleJump() { onJump?() }
    @objc private func handleReset() { onReset?() }
}
