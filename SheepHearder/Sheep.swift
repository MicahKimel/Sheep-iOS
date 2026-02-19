import SpriteKit
import GameplayKit

// MARK: - Entity Classes

class Sheep: SKNode {
    var body: SKShapeNode!
    var face: SKLabelNode!
    var velocity: CGVector = .zero
    var targetPosition: CGPoint?
    var isEscaping: Bool = false
    var fleeTarget: CGPoint?
    
    static let radius: CGFloat = 18
    static let speed: CGFloat = 90
    static let fleeSpeed: CGFloat = 140
    
    override init() {
        super.init()
        setup()
    }
    required init?(coder: NSCoder) { fatalError() }
    
    private func setup() {
        body = SKShapeNode(circleOfRadius: Sheep.radius)
        body.fillColor = UIColor(white: 0.95, alpha: 1.0)
        body.strokeColor = UIColor(white: 0.7, alpha: 1.0)
        body.lineWidth = 1.5
        addChild(body)
        
        // Fluffy texture with inner circle
        let fluff = SKShapeNode(circleOfRadius: Sheep.radius - 5)
        fluff.fillColor = UIColor(white: 1.0, alpha: 0.6)
        fluff.strokeColor = .clear
        addChild(fluff)
        
        face = SKLabelNode(text: "🐑")
        face.fontSize = 26
        face.verticalAlignmentMode = .center
        face.horizontalAlignmentMode = .center
        addChild(face)
        
        physicsBody = SKPhysicsBody(circleOfRadius: Sheep.radius)
        physicsBody?.categoryBitMask = PhysicsCategory.sheep
        physicsBody?.contactTestBitMask = PhysicsCategory.wolf
        physicsBody?.collisionBitMask = PhysicsCategory.boundary
        physicsBody?.isDynamic = true
        physicsBody?.linearDamping = 2.0
        physicsBody?.angularDamping = 1.0
        physicsBody?.allowsRotation = false
        physicsBody?.restitution = 0.3
    }
}

class Wolf: SKNode {
    var body: SKShapeNode!
    var face: SKLabelNode!
    var target: Sheep?
    var speed: CGFloat
    static let radius: CGFloat = 20
    
    init(speed: CGFloat = 70) {
        self.speed = speed
        super.init()
        setup()
    }
    required init?(coder: NSCoder) { fatalError() }
    
    private func setup() {
        body = SKShapeNode(circleOfRadius: Wolf.radius)
        body.fillColor = UIColor(red: 0.3, green: 0.15, blue: 0.05, alpha: 1.0)
        body.strokeColor = UIColor(red: 0.6, green: 0.3, blue: 0.1, alpha: 1.0)
        body.lineWidth = 1.5
        addChild(body)
        
        face = SKLabelNode(text: "🐺")
        face.fontSize = 28
        face.verticalAlignmentMode = .center
        face.horizontalAlignmentMode = .center
        addChild(face)
        
        physicsBody = SKPhysicsBody(circleOfRadius: Wolf.radius)
        physicsBody?.categoryBitMask = PhysicsCategory.wolf
        physicsBody?.contactTestBitMask = PhysicsCategory.sheep
        physicsBody?.collisionBitMask = PhysicsCategory.boundary
        physicsBody?.isDynamic = true
        physicsBody?.linearDamping = 1.0
        physicsBody?.angularDamping = 1.0
        physicsBody?.allowsRotation = false
        physicsBody?.restitution = 0.1
    }
}

// MARK: - Physics Categories

struct PhysicsCategory {
    static let sheep: UInt32    = 0b0001
    static let wolf: UInt32     = 0b0010
    static let boundary: UInt32 = 0b0100
}

// MARK: - Game Scene

class GameScene: SKScene, SKPhysicsContactDelegate {
    
    // MARK: - Properties
    var sheep: [Sheep] = []
    var wolves: [Wolf] = []
    
    var score: Int = 0
    var lives: Int = 5
    var isGameOver: Bool = false
    var waveNumber: Int = 1
    
    var scoreLabel: SKLabelNode!
    var livesLabel: SKLabelNode!
    var waveLabel: SKLabelNode!
    
    var lastCallPosition: CGPoint?
    var callRipple: SKShapeNode?
    
    var lastWolfSpawn: TimeInterval = 0
    var wolfSpawnInterval: TimeInterval = 5.0
    var lastWolfAvoidCheck: TimeInterval = 0
    
    var gameOverNode: SKNode?
    var backgroundNode: SKNode!
    
    // Safe zone (corral) for sheep
    var corralCenter: CGPoint!
    var corralRadius: CGFloat = 60
    
    // MARK: - Lifecycle
    
    override func didMove(to view: SKView) {
        setupPhysicsWorld()
        setupBackground()
        setupCorral()
        setupHUD()
        spawnInitialSheep()
        startWolfWaves()
    }
    
    // MARK: - Setup
    
    func setupPhysicsWorld() {
        physicsWorld.gravity = .zero
        physicsWorld.contactDelegate = self
        
        let border = SKPhysicsBody(edgeLoopFrom: frame)
        border.categoryBitMask = PhysicsCategory.boundary
        border.collisionBitMask = PhysicsCategory.sheep | PhysicsCategory.wolf
        physicsBody = border
    }
    
    func setupBackground() {
        // Green pasture gradient background
        let bg = SKSpriteNode(color: UIColor(red: 0.42, green: 0.72, blue: 0.35, alpha: 1.0), size: frame.size)
        bg.position = CGPoint(x: frame.midX, y: frame.midY)
        bg.zPosition = -10
        addChild(bg)
        
        // Add grass texture patches
        for _ in 0..<30 {
            let patch = SKLabelNode(text: "🌿")
            patch.fontSize = CGFloat.random(in: 14...22)
            patch.position = CGPoint(
                x: CGFloat.random(in: 20...frame.width - 20),
                y: CGFloat.random(in: 80...frame.height - 120)
            )
            patch.zPosition = -9
            patch.alpha = 0.5
            addChild(patch)
        }
        
        // Flowers
        for _ in 0..<12 {
            let flower = SKLabelNode(text: Bool.random() ? "🌸" : "🌼")
            flower.fontSize = CGFloat.random(in: 10...16)
            flower.position = CGPoint(
                x: CGFloat.random(in: 20...frame.width - 20),
                y: CGFloat.random(in: 80...frame.height - 120)
            )
            flower.zPosition = -9
            flower.alpha = 0.6
            addChild(flower)
        }
    }
    
    func setupCorral() {
        corralCenter = CGPoint(x: frame.midX, y: frame.midY)
        
        // Draw the corral (safe zone hint)
        let corralRing = SKShapeNode(circleOfRadius: corralRadius + 10)
        corralRing.strokeColor = UIColor(red: 0.7, green: 0.5, blue: 0.2, alpha: 0.4)
        corralRing.fillColor = UIColor(red: 0.8, green: 0.7, blue: 0.3, alpha: 0.08)
        corralRing.lineWidth = 3
        corralRing.lineDashPattern = [8, 4]
        corralRing.position = corralCenter
        corralRing.zPosition = -5
        addChild(corralRing)
        
        let corralLabel = SKLabelNode(text: "🏡 SAFE ZONE")
        corralLabel.fontSize = 11
        corralLabel.fontColor = UIColor(red: 0.5, green: 0.35, blue: 0.1, alpha: 0.7)
        corralLabel.fontName = "AvenirNext-Bold"
        corralLabel.position = CGPoint(x: corralCenter.x, y: corralCenter.y - corralRadius - 24)
        corralLabel.zPosition = -4
        addChild(corralLabel)
    }
    
    func setupHUD() {
        // HUD background strip
        let hudBg = SKShapeNode(rect: CGRect(x: 0, y: frame.height - 70, width: frame.width, height: 70))
        hudBg.fillColor = UIColor(red: 0.1, green: 0.1, blue: 0.05, alpha: 0.75)
        hudBg.strokeColor = .clear
        hudBg.zPosition = 50
        addChild(hudBg)
        
        // Score
        scoreLabel = SKLabelNode(text: "⭐ 0")
        scoreLabel.fontSize = 22
        scoreLabel.fontName = "AvenirNext-Bold"
        scoreLabel.fontColor = .white
        scoreLabel.horizontalAlignmentMode = .left
        scoreLabel.position = CGPoint(x: 16, y: frame.height - 48)
        scoreLabel.zPosition = 55
        addChild(scoreLabel)
        
        // Lives
        livesLabel = SKLabelNode(text: "❤️❤️❤️❤️❤️")
        livesLabel.fontSize = 18
        livesLabel.horizontalAlignmentMode = .center
        livesLabel.position = CGPoint(x: frame.midX, y: frame.height - 48)
        livesLabel.zPosition = 55
        addChild(livesLabel)
        
        // Wave
        waveLabel = SKLabelNode(text: "Wave 1")
        waveLabel.fontSize = 16
        waveLabel.fontName = "AvenirNext-DemiBold"
        waveLabel.fontColor = UIColor(red: 1.0, green: 0.85, blue: 0.3, alpha: 1.0)
        waveLabel.horizontalAlignmentMode = .right
        waveLabel.position = CGPoint(x: frame.width - 16, y: frame.height - 48)
        waveLabel.zPosition = 55
        addChild(waveLabel)
        
        // Instructions
        let instrLabel = SKLabelNode(text: "👆 Tap to call your sheep away from the wolves!")
        instrLabel.fontSize = 12
        instrLabel.fontName = "AvenirNext-Regular"
        instrLabel.fontColor = UIColor(white: 0.9, alpha: 0.8)
        instrLabel.horizontalAlignmentMode = .center
        instrLabel.position = CGPoint(x: frame.midX, y: 28)
        instrLabel.zPosition = 55
        addChild(instrLabel)
    }
    
    func spawnInitialSheep() {
        for _ in 0..<5 {
            spawnSheep()
        }
    }
    
    func spawnSheep() {
        let sheep = Sheep()
        let margin: CGFloat = 50
        let x = CGFloat.random(in: margin...frame.width - margin)
        let y = CGFloat.random(in: margin + 30...frame.height - 120)
        sheep.position = CGPoint(x: x, y: y)
        sheep.targetPosition = sheep.position
        self.sheep.append(sheep)
        addChild(sheep)
    }
    
    func startWolfWaves() {
        let wait = SKAction.wait(forDuration: 2.5)
        let spawn = SKAction.run { [weak self] in self?.spawnWolf() }
        run(SKAction.repeatForever(SKAction.sequence([wait, spawn])), withKey: "wolfSpawner")
    }
    
    func spawnWolf() {
        guard !isGameOver else { return }
        
        let wolf = Wolf(speed: 65 + CGFloat(waveNumber) * 8)
        
        // Spawn from edge
        let edge = Int.random(in: 0...3)
        var x: CGFloat = 0
        var y: CGFloat = 0
        switch edge {
        case 0: x = CGFloat.random(in: 0...frame.width); y = frame.height - 80
        case 1: x = CGFloat.random(in: 0...frame.width); y = 30
        case 2: x = 10; y = CGFloat.random(in: 30...frame.height - 80)
        default: x = frame.width - 10; y = CGFloat.random(in: 30...frame.height - 80)
        }
        
        wolf.position = CGPoint(x: x, y: y)
        wolves.append(wolf)
        addChild(wolf)
        
        // Wolf entrance animation
        wolf.setScale(0)
        wolf.run(SKAction.sequence([
            SKAction.scale(to: 1.3, duration: 0.2),
            SKAction.scale(to: 1.0, duration: 0.1)
        ]))
        
        // Assign target
        wolf.target = nearestSheep(to: wolf.position)
    }
    
    // MARK: - Game Logic
    
    func nearestSheep(to point: CGPoint) -> Sheep? {
        return sheep.min(by: {
            distance($0.position, point) < distance($1.position, point)
        })
    }
    
    func distance(_ a: CGPoint, _ b: CGPoint) -> CGFloat {
        return hypot(a.x - b.x, a.y - b.y)
    }
    
    // MARK: - Update
    
    override func update(_ currentTime: TimeInterval) {
        guard !isGameOver else { return }
        
        updateSheep()
        updateWolves()
        checkWolfEscapes(currentTime: currentTime)
        updateWaveProgression()
    }
    
    func updateSheep() {
        for sheep in sheep {
            var moveTarget = sheep.targetPosition ?? sheep.position
            
            // Flee from nearby wolves (highest priority)
            var fleeVector = CGVector.zero
            var fleeing = false
            
            for wolf in wolves {
                let dist = distance(sheep.position, wolf.position)
                let fleeRadius: CGFloat = 120
                if dist < fleeRadius {
                    let dx = sheep.position.x - wolf.position.x
                    let dy = sheep.position.y - wolf.position.y
                    let strength = (fleeRadius - dist) / fleeRadius
                    fleeVector.dx += dx * strength * 2
                    fleeVector.dy += dy * strength * 2
                    fleeing = true
                }
            }
            
            if fleeing {
                let len = hypot(fleeVector.dx, fleeVector.dy)
                if len > 0 {
                    let spd = Sheep.fleeSpeed
                    sheep.physicsBody?.velocity = CGVector(
                        dx: (fleeVector.dx / len) * spd,
                        dy: (fleeVector.dy / len) * spd
                    )
                }
            } else {
                // Move toward tap target
                let dx = moveTarget.x - sheep.position.x
                let dy = moveTarget.y - sheep.position.y
                let dist = hypot(dx, dy)
                if dist > 8 {
                    let spd = Sheep.speed
                    sheep.physicsBody?.velocity = CGVector(
                        dx: (dx / dist) * spd,
                        dy: (dy / dist) * spd
                    )
                } else {
                    sheep.physicsBody?.velocity = CGVector(
                        dx: sheep.physicsBody!.velocity.dx * 0.8,
                        dy: sheep.physicsBody!.velocity.dy * 0.8
                    )
                }
            }
            
            // Keep in bounds
            clampPosition(of: sheep)
        }
    }
    
    func updateWolves() {
        for wolf in wolves {
            // Re-target nearest sheep
            if wolf.target == nil || !sheep.contains(wolf.target!) {
                wolf.target = nearestSheep(to: wolf.position)
            }
            
            guard let target = wolf.target else { continue }
            
            let dx = target.position.x - wolf.position.x
            let dy = target.position.y - wolf.position.y
            let dist = hypot(dx, dy)
            
            if dist > 1 {
                wolf.physicsBody?.velocity = CGVector(
                    dx: (dx / dist) * wolf.speed,
                    dy: (dy / dist) * wolf.speed
                )
            }
            
            // Keep in bounds
            clampPosition(of: wolf)
        }
    }
    
    func clampPosition(of node: SKNode) {
        let margin: CGFloat = 10
        var pos = node.position
        pos.x = max(margin, min(frame.width - margin, pos.x))
        pos.y = max(margin + 30, min(frame.height - 80, pos.y))
        node.position = pos
    }
    
    func checkWolfEscapes(currentTime: TimeInterval) {
        guard currentTime - lastWolfAvoidCheck > 1.0 else { return }
        lastWolfAvoidCheck = currentTime
        
        var wolvesToRemove: [Wolf] = []
        
        for wolf in wolves {
            // Check if all sheep are far from this wolf
            let allSheepFar = sheep.allSatisfy { distance($0.position, wolf.position) > 180 }
            
            // Also if wolf reaches corral center (simulates wolf giving up or being shooed)
            let wolfNearCenter = distance(wolf.position, corralCenter) < 40
            
            if allSheepFar {
                score += 1
                wolvesToRemove.append(wolf)
                showScoreParticle(at: wolf.position, text: "+1 🌟")
            }
        }
        
        for wolf in wolvesToRemove {
            removeWolf(wolf)
        }
        
        updateScoreLabel()
    }
    
    func removeWolf(_ wolf: Wolf) {
        wolves.removeAll { $0 === wolf }
        let poof = SKEmitterNode()
        wolf.run(SKAction.sequence([
            SKAction.scale(to: 0, duration: 0.3),
            SKAction.removeFromParent()
        ]))
    }
    
    func updateWaveProgression() {
        let newWave = max(1, score / 5 + 1)
        if newWave != waveNumber {
            waveNumber = newWave
            waveLabel.text = "Wave \(waveNumber)"
            showWaveAnnouncement()
        }
    }
    
    func showWaveAnnouncement() {
        let node = SKLabelNode(text: "🌊 Wave \(waveNumber)!")
        node.fontSize = 36
        node.fontName = "AvenirNext-Bold"
        node.fontColor = UIColor(red: 1.0, green: 0.9, blue: 0.2, alpha: 1.0)
        node.position = CGPoint(x: frame.midX, y: frame.midY + 40)
        node.zPosition = 60
        addChild(node)
        
        node.setScale(0)
        node.run(SKAction.sequence([
            SKAction.scale(to: 1.2, duration: 0.3),
            SKAction.scale(to: 1.0, duration: 0.1),
            SKAction.wait(forDuration: 1.0),
            SKAction.group([
                SKAction.fadeOut(withDuration: 0.5),
                SKAction.moveBy(x: 0, y: 40, duration: 0.5)
            ]),
            SKAction.removeFromParent()
        ]))
    }
    
    // MARK: - Contact Detection
    
    func didBegin(_ contact: SKPhysicsContact) {
        let maskA = contact.bodyA.categoryBitMask
        let maskB = contact.bodyB.categoryBitMask
        
        let sheepMask = PhysicsCategory.sheep
        let wolfMask = PhysicsCategory.wolf
        
        if (maskA == sheepMask && maskB == wolfMask) ||
           (maskA == wolfMask && maskB == sheepMask) {
            
            let sheepBody = maskA == sheepMask ? contact.bodyA : contact.bodyB
            let wolfBody = maskA == wolfMask ? contact.bodyA : contact.bodyB
            
            if let sheepNode = sheepBody.node as? Sheep,
               let wolfNode = wolfBody.node as? Wolf {
                sheepCaught(sheep: sheepNode, by: wolfNode)
            }
        }
    }
    
    func sheepCaught(sheep caughtSheep: Sheep, by wolf: Wolf) {
        guard !isGameOver else { return }
        guard self.sheep.contains(caughtSheep) else { return }
        
        // Remove sheep
        self.sheep.removeAll { $0 === caughtSheep }
        showCaughtEffect(at: caughtSheep.position)
        caughtSheep.run(SKAction.sequence([
            SKAction.scale(to: 1.4, duration: 0.1),
            SKAction.fadeOut(withDuration: 0.3),
            SKAction.removeFromParent()
        ]))
        
        // Remove wolf (it got what it wanted)
        wolves.removeAll { $0 === wolf }
        wolf.run(SKAction.sequence([
            SKAction.wait(forDuration: 0.4),
            SKAction.scale(to: 0, duration: 0.2),
            SKAction.removeFromParent()
        ]))
        
        // Lose a life
        lives -= 1
        updateLivesLabel()
        
        // Screen flash
        let flash = SKSpriteNode(color: UIColor(red: 1, green: 0, blue: 0, alpha: 0.4), size: frame.size)
        flash.position = CGPoint(x: frame.midX, y: frame.midY)
        flash.zPosition = 80
        addChild(flash)
        flash.run(SKAction.sequence([
            SKAction.fadeOut(withDuration: 0.4),
            SKAction.removeFromParent()
        ]))
        
        // Respawn sheep after delay if still alive
        if lives > 0 {
            let wait = SKAction.wait(forDuration: 2.0)
            let respawn = SKAction.run { [weak self] in self?.spawnSheep() }
            run(SKAction.sequence([wait, respawn]))
        }
        
        if lives <= 0 {
            triggerGameOver()
        }
    }
    
    func showCaughtEffect(at position: CGPoint) {
        let labels = ["💨", "😱", "🐑💨"]
        for label in labels {
            let node = SKLabelNode(text: label)
            node.fontSize = 28
            node.position = position
            node.zPosition = 70
            addChild(node)
            node.run(SKAction.sequence([
                SKAction.group([
                    SKAction.moveBy(x: CGFloat.random(in: -30...30), y: 50, duration: 0.6),
                    SKAction.fadeOut(withDuration: 0.6)
                ]),
                SKAction.removeFromParent()
            ]))
        }
    }
    
    // MARK: - HUD Updates
    
    func updateScoreLabel() {
        scoreLabel.text = "⭐ \(score)"
        scoreLabel.run(SKAction.sequence([
            SKAction.scale(to: 1.3, duration: 0.1),
            SKAction.scale(to: 1.0, duration: 0.1)
        ]))
    }
    
    func updateLivesLabel() {
        let hearts = String(repeating: "❤️", count: max(0, lives)) + String(repeating: "🖤", count: max(0, 5 - lives))
        livesLabel.text = hearts
    }
    
    func showScoreParticle(at position: CGPoint, text: String) {
        let label = SKLabelNode(text: text)
        label.fontSize = 20
        label.fontName = "AvenirNext-Bold"
        label.fontColor = UIColor(red: 1.0, green: 0.9, blue: 0.1, alpha: 1.0)
        label.position = position
        label.zPosition = 70
        addChild(label)
        
        label.run(SKAction.sequence([
            SKAction.group([
                SKAction.moveBy(x: 0, y: 60, duration: 1.0),
                SKAction.sequence([
                    SKAction.wait(forDuration: 0.5),
                    SKAction.fadeOut(withDuration: 0.5)
                ])
            ]),
            SKAction.removeFromParent()
        ]))
    }
    
    // MARK: - Touch Handling
    
    override func touchesBegan(_ touches: Set<UITouch>, with event: UIEvent?) {
        guard let touch = touches.first else { return }
        let location = touch.location(in: self)
        
        if isGameOver {
            restartGame()
            return
        }
        
        callSheepTo(location: location)
    }
    
    func callSheepTo(location: CGPoint) {
        lastCallPosition = location
        
        // Visual ripple effect
        callRipple?.removeFromParent()
        let ripple = SKShapeNode(circleOfRadius: 5)
        ripple.position = location
        ripple.fillColor = UIColor(red: 1.0, green: 0.9, blue: 0.4, alpha: 0.8)
        ripple.strokeColor = UIColor(red: 1.0, green: 0.8, blue: 0.0, alpha: 1.0)
        ripple.lineWidth = 2
        ripple.zPosition = 40
        addChild(ripple)
        
        let expandAndFade = SKAction.group([
            SKAction.scale(to: 8, duration: 0.6),
            SKAction.fadeOut(withDuration: 0.6)
        ])
        ripple.run(SKAction.sequence([expandAndFade, SKAction.removeFromParent()]))
        callRipple = ripple
        
        // Show call icon
        let callIcon = SKLabelNode(text: "📢")
        callIcon.fontSize = 24
        callIcon.position = location
        callIcon.zPosition = 41
        addChild(callIcon)
        callIcon.run(SKAction.sequence([
            SKAction.group([
                SKAction.scale(to: 1.4, duration: 0.15),
                SKAction.moveBy(x: 0, y: 20, duration: 0.4)
            ]),
            SKAction.fadeOut(withDuration: 0.2),
            SKAction.removeFromParent()
        ]))
        
        // Update sheep targets - scatter around tap location
        for (i, sheep) in self.sheep.enumerated() {
            let offset = CGPoint(
                x: CGFloat.random(in: -30...30),
                y: CGFloat.random(in: -30...30)
            )
            let target = CGPoint(x: location.x + offset.x, y: location.y + offset.y)
            sheep.targetPosition = target
            
            // Baa sound effect label
            if i == 0 {
                let baa = SKLabelNode(text: "🐑 *baa!*")
                baa.fontSize = 14
                baa.fontName = "AvenirNext-Italic"
                baa.fontColor = UIColor(white: 0.9, alpha: 0.9)
                baa.position = sheep.position
                baa.zPosition = 60
                addChild(baa)
                baa.run(SKAction.sequence([
                    SKAction.group([
                        SKAction.moveBy(x: 0, y: 30, duration: 0.5),
                        SKAction.sequence([
                            SKAction.wait(forDuration: 0.2),
                            SKAction.fadeOut(withDuration: 0.3)
                        ])
                    ]),
                    SKAction.removeFromParent()
                ]))
            }
        }
    }
    
    // MARK: - Game Over
    
    func triggerGameOver() {
        isGameOver = true
        removeAction(forKey: "wolfSpawner")
        
        // Stop all movement
        for sheep in sheep { sheep.physicsBody?.velocity = .zero }
        for wolf in wolves { wolf.physicsBody?.velocity = .zero }
        
        showGameOverScreen()
    }
    
    func showGameOverScreen() {
        let overlay = SKSpriteNode(color: UIColor(red: 0, green: 0, blue: 0, alpha: 0.75), size: frame.size)
        overlay.position = CGPoint(x: frame.midX, y: frame.midY)
        overlay.zPosition = 100
        addChild(overlay)
        
        let container = SKNode()
        container.position = CGPoint(x: frame.midX, y: frame.midY)
        container.zPosition = 101
        addChild(container)
        gameOverNode = container
        
        let bg = SKShapeNode(rectOf: CGSize(width: 300, height: 340), cornerRadius: 20)
        bg.fillColor = UIColor(red: 0.15, green: 0.1, blue: 0.05, alpha: 0.95)
        bg.strokeColor = UIColor(red: 0.8, green: 0.6, blue: 0.2, alpha: 1.0)
        bg.lineWidth = 3
        container.addChild(bg)
        
        let wolfIcon = SKLabelNode(text: "🐺")
        wolfIcon.fontSize = 64
        wolfIcon.position = CGPoint(x: 0, y: 110)
        container.addChild(wolfIcon)
        
        let title = SKLabelNode(text: "GAME OVER")
        title.fontSize = 34
        title.fontName = "AvenirNext-Bold"
        title.fontColor = UIColor(red: 1.0, green: 0.3, blue: 0.2, alpha: 1.0)
        title.position = CGPoint(x: 0, y: 55)
        container.addChild(title)
        
        let subTitle = SKLabelNode(text: "The wolves got your sheep!")
        subTitle.fontSize = 14
        subTitle.fontName = "AvenirNext-Regular"
        subTitle.fontColor = UIColor(white: 0.75, alpha: 1.0)
        subTitle.position = CGPoint(x: 0, y: 25)
        container.addChild(subTitle)
        
        let scoreLine = SKLabelNode(text: "Final Score: \(score) ⭐")
        scoreLine.fontSize = 26
        scoreLine.fontName = "AvenirNext-Bold"
        scoreLine.fontColor = UIColor(red: 1.0, green: 0.9, blue: 0.2, alpha: 1.0)
        scoreLine.position = CGPoint(x: 0, y: -20)
        container.addChild(scoreLine)
        
        let waveLine = SKLabelNode(text: "Reached Wave \(waveNumber)")
        waveLine.fontSize = 18
        waveLine.fontName = "AvenirNext-DemiBold"
        waveLine.fontColor = UIColor(red: 0.6, green: 0.9, blue: 0.6, alpha: 1.0)
        waveLine.position = CGPoint(x: 0, y: -55)
        container.addChild(waveLine)
        
        let tap = SKLabelNode(text: "Tap anywhere to play again!")
        tap.fontSize = 16
        tap.fontName = "AvenirNext-DemiBold"
        tap.fontColor = UIColor(white: 0.9, alpha: 0.9)
        tap.position = CGPoint(x: 0, y: -110)
        container.addChild(tap)
        
        let pulse = SKAction.repeatForever(SKAction.sequence([
            SKAction.fadeAlpha(to: 0.3, duration: 0.7),
            SKAction.fadeAlpha(to: 1.0, duration: 0.7)
        ]))
        tap.run(pulse)
        
        container.setScale(0)
        container.run(SKAction.sequence([
            SKAction.scale(to: 1.1, duration: 0.3),
            SKAction.scale(to: 1.0, duration: 0.15)
        ]))
    }
    
    func restartGame() {
        // Clean up
        for sheep in sheep { sheep.removeFromParent() }
        for wolf in wolves { wolf.removeFromParent() }
        sheep.removeAll()
        wolves.removeAll()
        
        gameOverNode?.removeFromParent()
        
        score = 0
        lives = 5
        waveNumber = 1
        isGameOver = false
        
        updateScoreLabel()
        updateLivesLabel()
        waveLabel.text = "Wave 1"
        
        // Remove all non-HUD children except bg and corral
        children.forEach { node in
            if node.zPosition < 0 || (node.zPosition >= 0 && node.zPosition < 45 && node !== backgroundNode) {
                // Keep permanent nodes
            }
        }
        
        spawnInitialSheep()
        startWolfWaves()
    }
}