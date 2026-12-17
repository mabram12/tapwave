import SpriteKit
import UIKit

enum Judgment {
    case perfect, great, good, miss

    var text: String {
        switch self {
        case .perfect: return "PERFECT"
        case .great: return "GREAT"
        case .good: return "GOOD"
        case .miss: return "MISS"
        }
    }

    var points: Int {
        switch self {
        case .perfect: return 300
        case .great: return 200
        case .good: return 100
        case .miss: return 0
        }
    }
}

struct GameSettings {
    var approachTime: Double = 1.4
    var offset: Double = 0
    var haptics: Bool = true
}

/// The playfield: four lanes, notes falling toward a hit line in sync with the song clock.
final class GameScene: SKScene {
    static let laneCount = 4
    static let perfectWindow = 0.045
    static let greatWindow = 0.09
    static let goodWindow = 0.14

    private enum NoteState { case pending, hit, missed }

    let song: Song
    let skin: Skin
    let player: SongPlayer
    let settings: GameSettings
    var onFinish: ((GameResult) -> Void)?

    private var states: [NoteState]
    private var laneQueues: [[Int]] = Array(repeating: [], count: GameScene.laneCount)
    private var laneHeads: [Int] = Array(repeating: 0, count: GameScene.laneCount)
    private var nodes: [Int: SKNode] = [:]
    private var nextSpawn = 0
    private var nextPulse = 0
    private var finished = false

    private(set) var result = GameResult(score: 0, maxCombo: 0, perfect: 0, great: 0, good: 0, miss: 0, failed: false)
    private var combo = 0
    private var health: Double = 100

    // Nodes
    private let background = SKSpriteNode()
    private let flash = SKSpriteNode(color: .white, size: .zero)
    private let field = SKNode()
    private var laneFlashes: [SKShapeNode] = []
    private var receptors: [SKShapeNode] = []
    private let scoreLabel = SKLabelNode(fontNamed: "AvenirNext-Heavy")
    private let comboLabel = SKLabelNode(fontNamed: "AvenirNext-Heavy")
    private let comboCaption = SKLabelNode(fontNamed: "AvenirNext-DemiBold")
    private let judgeLabel = SKLabelNode(fontNamed: "AvenirNext-HeavyItalic")
    private let progressBar = SKSpriteNode()
    private let healthBar = SKSpriteNode()
    private let healthBack = SKSpriteNode()
    private let haptic = UIImpactFeedbackGenerator(style: .light)
    private let missHaptic = UINotificationFeedbackGenerator()

    init(size: CGSize, song: Song, skin: Skin, player: SongPlayer, settings: GameSettings) {
        self.song = song
        self.skin = skin
        self.player = player
        self.settings = settings
        self.states = Array(repeating: .pending, count: song.notes.count)
        super.init(size: size)
        scaleMode = .resizeFill
        for note in song.notes { laneQueues[note.lane].append(note.id) }
    }

    required init?(coder aDecoder: NSCoder) { fatalError("init(coder:) has not been implemented") }

    // MARK: Layout

    private var laneWidth: CGFloat { size.width / CGFloat(Self.laneCount) }
    private var hitY: CGFloat { max(110, size.height * 0.16) }
    private var spawnY: CGFloat { size.height + 40 }

    override func didMove(to view: SKView) {
        backgroundColor = UIColor(hex: skin.backgroundTop)
        view.isMultipleTouchEnabled = true
        if background.parent == nil { buildNodes() }
        layout()
        haptic.prepare()
    }

    override func didChangeSize(_ oldSize: CGSize) {
        super.didChangeSize(oldSize)
        if background.parent != nil { layout() }
    }

    private func gradientTexture(size: CGSize) -> SKTexture {
        let renderer = UIGraphicsImageRenderer(size: CGSize(width: 8, height: 256))
        let image = renderer.image { ctx in
            let colors = [UIColor(hex: skin.backgroundTop).cgColor, UIColor(hex: skin.backgroundBottom).cgColor] as CFArray
            if let g = CGGradient(colorsSpace: CGColorSpaceCreateDeviceRGB(), colors: colors, locations: [0, 1]) {
                ctx.cgContext.drawLinearGradient(g, start: .zero, end: CGPoint(x: 0, y: 256), options: [])
            }
        }
        return SKTexture(image: image)
    }

    private func buildNodes() {
        removeAllChildren()
        background.texture = gradientTexture(size: size)
        background.zPosition = -10
        addChild(background)

        flash.color = skin.accentColor
        flash.alpha = 0
        flash.zPosition = -9
        flash.blendMode = .add
        addChild(flash)

        addChild(field)

        for lane in 0..<Self.laneCount {
            let lf = SKShapeNode()
            lf.fillColor = skin.laneColor(lane).withAlphaComponent(0.25)
            lf.strokeColor = .clear
            lf.alpha = 0
            lf.zPosition = -5
            addChild(lf)
            laneFlashes.append(lf)

            let r = SKShapeNode(circleOfRadius: 10)
            r.strokeColor = skin.laneColor(lane)
            r.lineWidth = 3
            r.fillColor = skin.laneColor(lane).withAlphaComponent(0.12)
            r.glowWidth = 2
            r.zPosition = 2
            addChild(r)
            receptors.append(r)
        }

        scoreLabel.fontSize = 28
        scoreLabel.horizontalAlignmentMode = .right
        scoreLabel.fontColor = .white
        scoreLabel.zPosition = 20
        scoreLabel.text = "0"
        addChild(scoreLabel)

        comboLabel.fontSize = 54
        comboLabel.fontColor = .white
        comboLabel.alpha = 0
        comboLabel.zPosition = 20
        addChild(comboLabel)

        comboCaption.fontSize = 14
        comboCaption.fontColor = skin.accentColor
        comboCaption.text = "COMBO"
        comboCaption.alpha = 0
        comboCaption.zPosition = 20
        addChild(comboCaption)

        judgeLabel.fontSize = 30
        judgeLabel.alpha = 0
        judgeLabel.zPosition = 21
        addChild(judgeLabel)

        progressBar.color = skin.accentColor
        progressBar.anchorPoint = CGPoint(x: 0, y: 0.5)
        progressBar.zPosition = 20
        addChild(progressBar)

        healthBack.color = UIColor.white.withAlphaComponent(0.15)
        healthBack.anchorPoint = CGPoint(x: 0, y: 0.5)
        healthBack.zPosition = 19
        addChild(healthBack)
        healthBar.color = UIColor(hex: 0x6CFF8F)
        healthBar.anchorPoint = CGPoint(x: 0, y: 0.5)
        healthBar.zPosition = 20
        addChild(healthBar)
    }

    private func layout() {
        background.size = size
        background.position = CGPoint(x: size.width / 2, y: size.height / 2)
        flash.size = size
        flash.position = background.position

        for lane in 0..<Self.laneCount {
            let x = laneX(lane)
            let rect = CGRect(x: -laneWidth / 2 + 3, y: 0, width: laneWidth - 6, height: size.height)
            laneFlashes[lane].path = CGPath(roundedRect: rect, cornerWidth: 12, cornerHeight: 12, transform: nil)
            laneFlashes[lane].position = CGPoint(x: x, y: 0)

            let radius = min(laneWidth * 0.36, 38)
            receptors[lane].path = CGPath(ellipseIn: CGRect(x: -radius, y: -radius, width: radius * 2, height: radius * 2), transform: nil)
            receptors[lane].position = CGPoint(x: x, y: hitY)
        }

        // Faint lane dividers.
        field.removeAllChildren()
        for i in 1..<Self.laneCount {
            let line = SKSpriteNode(color: UIColor.white.withAlphaComponent(0.06), size: CGSize(width: 1, height: size.height))
            line.position = CGPoint(x: CGFloat(i) * laneWidth, y: size.height / 2)
            line.zPosition = -6
            field.addChild(line)
        }
        let hitLine = SKSpriteNode(color: skin.accentColor.withAlphaComponent(0.5), size: CGSize(width: size.width, height: 2))
        hitLine.position = CGPoint(x: size.width / 2, y: hitY)
        hitLine.zPosition = 1
        field.addChild(hitLine)

        let top = size.height - 70
        scoreLabel.position = CGPoint(x: size.width - 18, y: top)
        comboLabel.position = CGPoint(x: size.width / 2, y: size.height * 0.55)
        comboCaption.position = CGPoint(x: size.width / 2, y: size.height * 0.55 - 22)
        judgeLabel.position = CGPoint(x: size.width / 2, y: hitY + 110)

        progressBar.position = CGPoint(x: 0, y: size.height - 2)
        progressBar.size = CGSize(width: 0, height: 4)
        healthBack.position = CGPoint(x: 70, y: top + 10)
        healthBack.size = CGSize(width: size.width * 0.35, height: 8)
        healthBar.position = healthBack.position
        updateHealthBar()
    }

    private func laneX(_ lane: Int) -> CGFloat { laneWidth * (CGFloat(lane) + 0.5) }

    // MARK: Notes

    private func makeNoteNode(lane: Int) -> SKNode {
        let w = min(laneWidth * 0.78, 86)
        let color = skin.laneColor(lane)
        let node: SKShapeNode
        switch skin.shape {
        case .pill:
            node = SKShapeNode(rectOf: CGSize(width: w, height: 24), cornerRadius: 12)
        case .circle:
            node = SKShapeNode(circleOfRadius: min(w / 2, 26))
        case .square:
            node = SKShapeNode(rectOf: CGSize(width: w * 0.8, height: 26), cornerRadius: 2)
        case .diamond:
            let p = CGMutablePath()
            let hw = min(w / 2, 28), hh: CGFloat = 20
            p.move(to: CGPoint(x: 0, y: hh)); p.addLine(to: CGPoint(x: hw, y: 0))
            p.addLine(to: CGPoint(x: 0, y: -hh)); p.addLine(to: CGPoint(x: -hw, y: 0)); p.closeSubpath()
            node = SKShapeNode(path: p)
        }
        node.fillColor = color
        node.strokeColor = UIColor.white.withAlphaComponent(0.85)
        node.lineWidth = 2
        node.zPosition = 5
        return node
    }

    private func y(for noteTime: Double, now: Double) -> CGFloat {
        let fraction = (noteTime - now) / settings.approachTime
        return hitY + CGFloat(fraction) * (spawnY - hitY)
    }

    // MARK: Loop

    override func update(_ currentTime: TimeInterval) {
        guard !finished else { return }
        let now = player.time + settings.offset
        let notes = song.notes

        // Spawn
        while nextSpawn < notes.count && notes[nextSpawn].time - now < settings.approachTime {
            let n = notes[nextSpawn]
            let node = makeNoteNode(lane: n.lane)
            node.position = CGPoint(x: laneX(n.lane), y: y(for: n.time, now: now))
            addChild(node)
            nodes[n.id] = node
            nextSpawn += 1
        }

        // Move + auto-miss
        for (id, node) in nodes {
            let note = notes[id]
            node.position.y = y(for: note.time, now: now)
            if states[id] == .pending && now - note.time > Self.goodWindow {
                judge(id, .miss)
            }
        }

        // Beat pulses
        while nextPulse < song.pulses.count && song.pulses[nextPulse] <= now {
            flash.removeAllActions()
            flash.alpha = 0.08
            flash.run(.fadeAlpha(to: 0, duration: 0.18))
            for r in receptors {
                r.removeAction(forKey: "pulse")
                r.setScale(1.08)
                r.run(.scale(to: 1, duration: 0.15), withKey: "pulse")
            }
            nextPulse += 1
        }

        if song.duration > 0 {
            progressBar.size.width = size.width * CGFloat(max(0, min(1, now / song.duration)))
        }

        let allJudged = !states.contains(.pending)
        if (allJudged && now > (notes.last?.time ?? 0) + 1.5) || now > song.duration {
            finish(failed: false)
        }
    }

    // MARK: Input

    override func touchesBegan(_ touches: Set<UITouch>, with event: UIEvent?) {
        guard !finished, !isPaused else { return }
        let now = player.time + settings.offset
        for touch in touches {
            let x = touch.location(in: self).x
            let lane = min(Self.laneCount - 1, max(0, Int(x / laneWidth)))
            tapLane(lane, at: now)
        }
    }

    private func tapLane(_ lane: Int, at now: Double) {
        let lf = laneFlashes[lane]
        lf.removeAllActions()
        lf.alpha = 1
        lf.run(.fadeOut(withDuration: 0.18))
        receptors[lane].fillColor = skin.laneColor(lane).withAlphaComponent(0.5)
        receptors[lane].run(.sequence([.wait(forDuration: 0.08), .run { [weak self] in
            guard let self else { return }
            self.receptors[lane].fillColor = self.skin.laneColor(lane).withAlphaComponent(0.12)
        }]))

        // Earliest pending note in this lane.
        var head = laneHeads[lane]
        let queue = laneQueues[lane]
        while head < queue.count && states[queue[head]] != .pending { head += 1 }
        laneHeads[lane] = head
        guard head < queue.count else { return }
        let id = queue[head]
        let delta = abs(song.notes[id].time - now)
        guard delta <= Self.goodWindow else { return }

        let j: Judgment
        if delta <= Self.perfectWindow { j = .perfect }
        else if delta <= Self.greatWindow { j = .great }
        else { j = .good }
        judge(id, j)
    }

    private func judge(_ id: Int, _ j: Judgment) {
        guard states[id] == .pending else { return }
        let lane = song.notes[id].lane
        states[id] = j == .miss ? .missed : .hit

        switch j {
        case .perfect: result.perfect += 1
        case .great: result.great += 1
        case .good: result.good += 1
        case .miss: result.miss += 1
        }

        if j == .miss {
            combo = 0
            health = max(0, health - 9)
            if let node = nodes[id] {
                node.run(.sequence([.group([.fadeOut(withDuration: 0.25), .scale(to: 0.6, duration: 0.25)]), .removeFromParent()]))
                nodes[id] = nil
            }
            if settings.haptics { missHaptic.notificationOccurred(.warning) }
        } else {
            combo += 1
            result.maxCombo = max(result.maxCombo, combo)
            let multiplier = 1 + min(3, combo / 10)
            result.score += j.points * multiplier
            health = min(100, health + (j == .perfect ? 3 : 2))
            if let node = nodes[id] {
                node.removeFromParent()
                nodes[id] = nil
            }
            burst(lane: lane, judgment: j)
            if settings.haptics && j == .perfect { haptic.impactOccurred(intensity: 0.6) }
        }

        updateHUD(j)
        if health <= 0 { finish(failed: true) }
    }

    private func burst(lane: Int, judgment: Judgment) {
        let center = CGPoint(x: laneX(lane), y: hitY)
        let color = skin.laneColor(lane)
        let count = judgment == .perfect ? 10 : 6
        for i in 0..<count {
            let dot = SKShapeNode(circleOfRadius: judgment == .perfect ? 5 : 4)
            dot.fillColor = color
            dot.strokeColor = .clear
            dot.position = center
            dot.zPosition = 8
            dot.blendMode = .add
            addChild(dot)
            let angle = CGFloat(i) / CGFloat(count) * .pi * 2
            let dist: CGFloat = judgment == .perfect ? 70 : 45
            let move = SKAction.moveBy(x: cos(angle) * dist, y: sin(angle) * dist, duration: 0.3)
            move.timingMode = .easeOut
            dot.run(.sequence([.group([move, .fadeOut(withDuration: 0.3), .scale(to: 0.3, duration: 0.3)]), .removeFromParent()]))
        }
        let ring = SKShapeNode(circleOfRadius: min(laneWidth * 0.36, 38))
        ring.strokeColor = color
        ring.lineWidth = 4
        ring.position = center
        ring.zPosition = 7
        addChild(ring)
        ring.run(.sequence([.group([.scale(to: 1.6, duration: 0.25), .fadeOut(withDuration: 0.25)]), .removeFromParent()]))
    }

    private func updateHUD(_ j: Judgment) {
        scoreLabel.text = result.score.formatted()

        judgeLabel.text = j.text
        switch j {
        case .perfect: judgeLabel.fontColor = skin.accentColor
        case .great: judgeLabel.fontColor = UIColor(hex: 0x7CFFB2)
        case .good: judgeLabel.fontColor = UIColor(hex: 0x8EC9FF)
        case .miss: judgeLabel.fontColor = UIColor(hex: 0xFF5A6E)
        }
        judgeLabel.removeAllActions()
        judgeLabel.alpha = 1
        judgeLabel.setScale(1.25)
        judgeLabel.run(.sequence([.scale(to: 1, duration: 0.08), .wait(forDuration: 0.35), .fadeOut(withDuration: 0.2)]))

        if combo >= 5 {
            comboLabel.text = "\(combo)"
            comboLabel.alpha = 0.9
            comboCaption.alpha = 0.9
            comboLabel.removeAllActions()
            comboLabel.setScale(1.12)
            comboLabel.run(.scale(to: 1, duration: 0.1))
            if combo % 50 == 0 {
                comboCaption.text = "\(combo) COMBO!"
                comboCaption.run(.sequence([.wait(forDuration: 1.0), .run { [weak self] in self?.comboCaption.text = "COMBO" }]))
            }
        } else {
            comboLabel.alpha = 0
            comboCaption.alpha = 0
        }
        updateHealthBar()
    }

    private func updateHealthBar() {
        let fraction = CGFloat(health / 100)
        healthBar.size = CGSize(width: healthBack.size.width * fraction, height: 8)
        healthBar.color = health > 50 ? UIColor(hex: 0x6CFF8F) : (health > 25 ? UIColor(hex: 0xFFD23D) : UIColor(hex: 0xFF4D5E))
    }

    private func finish(failed: Bool) {
        guard !finished else { return }
        finished = true
        result.failed = failed
        if failed {
            // Count the rest as misses so accuracy reflects the whole chart.
            for i in states.indices where states[i] == .pending {
                states[i] = .missed
                result.miss += 1
            }
            player.pause()
        }
        let r = result
        run(.wait(forDuration: failed ? 0.6 : 0.2)) { [weak self] in
            self?.onFinish?(r)
        }
    }
}
