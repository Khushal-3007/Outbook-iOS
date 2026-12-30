import SwiftUI
import Combine
import Charts

struct Drill: Codable, Identifiable {
    let course: String
    let skill: String
    let prompt: String
    let line: String
    let feedback: String
    var choices: [String] = []
    var branch: GambitBranch? = nil
    var clue: String? = nil
    var rootFEN: String? = nil
    var id: String { [course, skill, rootFEN ?? "", line, branch?.rawValue ?? ""].joined(separator: "|") }
    var reviewKey: String {
        guard let pos = position else { return id }
        // Position keys include side, castling rights and en passant, never the move counters.
        return [course,skill,keyOf(pos.fen)].joined(separator:"|")
    }
    var topic: String { branch.map { course + " · " + $0.rawValue } ?? course }
    var tokens: [String] { line.split(separator: " ").map(String.init) }
    var black: Bool { tokens.count.isMultiple(of: 2) != (rootFEN?.contains(" b ") == true) }
    var answer: String { tokens.last ?? "" }
    var position: Position? {
        var board = Position(fen: rootFEN ?? startFEN)
        for move in tokens.dropLast() {
            board = board?.play(move)
            if board == nil { return nil }
        }
        return board
    }

    static let checks: [Drill] = [
        Drill(course: "Development", skill: "Diagnostic", prompt: "Develop a knight to attack the black e-pawn.", line: "e4 e5 Nf3", feedback: "The knight on f3 attacks e5. It also leaves room for kingside castling."),
        Drill(course: "Central tension", skill: "Diagnostic", prompt: "Use a pawn to capture the white pawn on d4.", line: "e4 c5 Nf3 d6 d4 cxd4", feedback: "Black trades a flank pawn for a central pawn and opens the c-file for a rook."),
        Drill(course: "King safety", skill: "Diagnostic", prompt: "Move the king and rook in one turn.", line: "e4 e5 Nf3 Nc6 Bc4 Bc5 O-O", feedback: "Castling puts the king on g1 and the rook on f1. The king cannot pass through an attacked square."),
        Drill(course: "Mate in one", skill: "Diagnostic", prompt: "Finish the game with a single move.", line: "f3 e5 g4 Qh4#", feedback: "The queen checks along h4–e1. White cannot capture, interpose or escape.")
    ]

    static func deck(for course: Course, skill: String) -> [Drill] {
        if course.title == Gambit.title { return Gambit.deck(skill) }
        switch skill {
        case "Recall":
            let tokens = course.line.split(separator: " ")
            return tokens.indices.map { i in
                Drill(course: course.title, skill: skill, prompt: "Recall the next move from the course.", line: tokens.prefix(i+1).joined(separator:" "), feedback: course.notes.indices.contains(i) ? course.notes[i] : "")
            }
        case "Adapt":
            return course.alternatives.enumerated().map { index, line in
                Drill(course: course.title, skill: skill, prompt: "The line has changed. How would you respond?", line: line, feedback: course.guides.indices.contains(index) ? course.guides[index] : "This is one continuation from the course.")
            }
        case "Transfer":
            return [Drill(course: course.title, skill: skill, prompt: "Apply the idea to another position.", line: course.transfer, feedback: course.transferNote)]
        default:
            let ideas: [(String,String,String,String)] = [
                ("e4 e5 Nf3 Nc6 Bc4", "Develop a bishop to put pressure on f7.", "It aims at the pawn beside Black’s king.", "It attacks the knight on c6."),
                ("e4 e5 Nf3 Nc6 d4", "Challenge e5 with a central pawn.", "It invites a central exchange.", "It blocks the c1 bishop."),
                ("e4 e5 Nf3 Nc6 Bb5", "Attack the knight defending e5 with a bishop.", "It pressures a defender of e5.", "It gives an immediate check."),
                ("d4 d5 Bf4", "Develop the c1 bishop to control e5 and attack c7.", "It gets outside a possible e3 pawn chain.", "It attacks the d5 pawn."),
                ("d4 d5 c4", "Challenge the d5 pawn from the flank.", "It invites Black’s central pawn away from d5.", "It directly protects d4."),
                ("e4 c5", "Use a flank pawn to contest d4 in one move.", "It controls d4 without occupying e5.", "It directly attacks e4."),
                ("e4 c6", "Prepare a ...d5 break using the c-pawn.", "It supports d5 without putting a pawn on e6.", "It allows immediate ...Nc6."),
                ("e4 e6", "Prepare a ...d5 break using the e-pawn.", "It supports d5 but limits the c8 bishop.", "It directly attacks e4.")
            ]
            let titles = ["Italian", "Scotch", "Ruy", "London", "Queen", "Sicilian", "Caro", "French"]
            guard let index = titles.firstIndex(where:{ course.title.hasPrefix($0) }) else { return [] }
            let i = ideas[index]
            return [Drill(course: course.title, skill: skill, prompt: i.1, line: i.0, feedback: i.2, choices: [i.2,i.3])]
        }
    }
}

struct Attempt: Codable, Identifiable {
    let id: UUID
    let session: UUID
    let date: Date
    let item: Drill
    let move: String
    let reason: String
    let outcome: String
    let hints: Int
    let assisted: Bool
    let seconds: Double
    let step: Int
    let due: Date
    var scored: Bool { ["Correct","Partial","Missed"].contains(outcome) }
}

@MainActor final class TrainingLog: ObservableObject {
    @Published var attempts: [Attempt] = [] {
        didSet {
            guard !recovering else { return }
            if attempts.isEmpty { UserDefaults.standard.removeObject(forKey: "outbook.snoozes") }
            do {
                try FileManager.default.createDirectory(at: file.deletingLastPathComponent(), withIntermediateDirectories: true)
                try JSONEncoder().encode(attempts).write(to: file, options: [.atomic, .completeFileProtection])
                error = nil
            } catch {
                attempts = oldValue
                self.error = "Unable to save practice. Check available storage and try again."
            }
        }
    }
    @Published var error: String?
    private var recovering = false
    private let file = URL.applicationSupportDirectory.appending(path:"training-v1.json")
    private let session = UUID()
    private let now: () -> Date
    init(now: @escaping () -> Date = Date.init) {
        self.now = now
        if FileManager.default.fileExists(atPath: file.path) {
            do { attempts = try JSONDecoder().decode([Attempt].self, from: Data(contentsOf:file)) }
            catch {
                recovering = true
                self.error = "Practice history could not be read. Saving is paused to protect it."
            }
        }
    }

    private var reviewKeys = [String:String]()
    func key(_ item:Drill) -> String {
        let id = item.id
        if let cached = reviewKeys[id] { return cached }
        let key = item.reviewKey
        reviewKeys[id] = key
        return key
    }

    @discardableResult
    func scheduleReview(_ item:Drill) -> Bool {
        guard !recovering, let position = item.position, position.play(item.answer) != nil else { return false }
        let address = key(item)
        let date = now()
        if let prior = attempts.last(where:{key($0.item) == address}), deadline(prior) <= date { return true }
        let pending = Attempt(id: UUID(),session:session,date:date,item:item,move:"",reason:"",
                              outcome:"Scheduled",hints:0,assisted:false,seconds:0,step:-1,due:date)
        if let i = attempts.lastIndex(where: { key($0.item) == address }), attempts[i].outcome == "Scheduled" {
            var copy = attempts
            copy[i] = pending
            attempts = copy
        } else {
            attempts.append(pending)
        }
        return error == nil
    }

    var queue: [Attempt] {
        var seen = Set<String>()
        return attempts.reversed().filter { seen.insert(key($0.item)).inserted }.sorted { deadline($0) < deadline($1) }
    }
    var dueCount: Int { queue.filter { deadline($0) <= now() }.count }
    func snooze(_ entry: Attempt) {
        var dates = UserDefaults.standard.dictionary(forKey: "outbook.snoozes") as? [String:Date] ?? [:]
        dates[entry.id.uuidString] = now().addingTimeInterval(86400)
        UserDefaults.standard.set(dates, forKey:"outbook.snoozes")
        objectWillChange.send()
    }
    func deadline(_ entry: Attempt) -> Date {
        (UserDefaults.standard.dictionary(forKey:"outbook.snoozes")?[entry.id.uuidString] as? Date) ?? entry.due
    }
    func record(_ item: Drill, move: String, reason: String, hints: Int, started: Date, exposed: Bool = false) -> Attempt? {
        guard !recovering else { return nil }
        let date = now()
        let address = key(item)
        let previous = attempts.last { $0.outcome != "Scheduled" && key($0.item) == address }
        let repeatSoon = previous.map { date.timeIntervalSince($0.date) < 600 } ?? false
        let aided = hints > 0 || repeatSoon || exposed
        let outcome: String
        if move.isEmpty { outcome = "Exposed" }
        else if move == item.answer {
            outcome = item.choices.isEmpty || reason == item.feedback ? "Correct" : "Partial"
        } else if item.course == Gambit.title || item.skill == "Game review" {
            outcome = "Alternative"
        } else { outcome = ["Recall","Diagnostic"].contains(item.skill) ? "Missed" : "Unverified" }
        let days = [1,3,7,14,30]
        let prior = max(-1, min(previous?.step ?? -1, days.count-1))
        let step = outcome == "Correct" && !aided ? min(prior+1,4) : 0
        let due = date.addingTimeInterval(Double(days[step]) * 86400)
        let record = Attempt(id: UUID(), session: session, date: date, item: item, move: move, reason: reason, outcome: outcome, hints: hints, assisted: aided, seconds: max(0,date.timeIntervalSince(started)), step: step, due: due)
        attempts.append(record)
        return error == nil ? record : nil
    }
}

private struct PracticeRound: View {
    @EnvironmentObject var log: TrainingLog
    let item: Drill
    let next: () -> Void
    var nextTitle = "Next position"
    var exposed = false
    @State private var hints = 0
    @State private var move = ""
    @State private var reason = ""
    @State private var result: Attempt?
    @State private var start = Date()
    @State private var choices: [String] = []
    @State private var flipped = false

    var body: some View {
        ScrollView {
            if let pos = item.position, let key = pos.moves.first(where: { $0.san == item.answer }), let after = pos.play(key.uci) {
                VStack(alignment:.leading,spacing:10) {
                    HStack {
                        Text(item.course).font(.system(.title,design:.serif))
                        Spacer()
                        Button("Flip",systemImage:"arrow.triangle.2.circlepath") { flipped.toggle() }.labelStyle(.iconOnly).frame(width:44,height:44)
                    }
                    if let branch = item.branch {
                        Text("\(branch.rawValue) · \(item.black ? "Black" : "White")").font(.subheadline.weight(.semibold)).foregroundStyle(Color.sage)
                    }
                    Text(item.prompt).font(.system(.title3,design:.serif)).fixedSize(horizontal:false,vertical:true).padding(.bottom,4)
                    if let result {
                        feedback(result)
                        if let played=pos.moves.first(where:{$0.san==result.move}),let reached=pos.play(played.uci){
                            DrillVerdict(before:pos,played:played,after:reached,flipped:flipped != item.black).id(result.id)
                        }
                    }
                    if result == nil && hints == 6 {
                        Diagram(fen:after.fen,flipped:flipped != item.black,last:key.uci)
                            .accessibilityLabel("After \(item.answer)")
                    } else if result == nil {
                        InteractiveBoard(position:pos, flipped:flipped != item.black, last:pos.moves.first(where:{$0.san==move})?.uci ?? (hints >= (item.clue == nil ? 2 : 3) ? String(key.uci.dropFirst(2).prefix(2)) : "")) { token in
                            if let ply = pos.moves.first(where: { $0.uci == token }) { move = ply.san }
                        }
                    }
                    if result == nil {
                        HStack {
                            Text(item.black ? "Black to move" : "White to move").font(.headline)
                            Spacer()
                            Menu(move.isEmpty ? "Legal moves" : "Selected · "+move) {
                                ForEach(pos.moves,id:\.uci) { ply in Button(ply.san) { move = ply.san } }
                            }
                        }
                        if !choices.isEmpty && !move.isEmpty {
                            Text(item.branch == nil ? "Why play this move?" : "What is your plan?").font(.headline)
                            ForEach(choices,id:\.self) { text in
                                Button { reason = text } label: {
                                    Label(text,systemImage:reason == text ? "checkmark.circle.fill" : "circle").multilineTextAlignment(.leading).frame(minHeight:44)
                                }
                            }
                        }
                        if hints > 0 { Text(hint(key.uci)).foregroundStyle(Color.captionInk) }
                        HStack {
                            Button(hints == 6 ? "Shown" : hints == 4 ? "Reveal answer" : hints == 5 ? "Show move" : "Hint \(hints+1) of 6") {
                                hints += 1
                            }.disabled(hints == 6)
                            Spacer()
                            Button(move.isEmpty ? "Submit" : "Submit \(move)") {
                                result = log.record(item,move:move,reason:reason,hints:hints,started:start,exposed:exposed)
                            }.disabled(move.isEmpty || (!choices.isEmpty && reason.isEmpty)).buttonStyle(PaperButton())
                        }.controlSize(.large)
                        Text(move.isEmpty ? "Tap a piece and its destination to select your move." : "Change your move before submitting. Hints count as assisted.").font(.footnote).foregroundStyle(Color.captionInk)
                    }
                    if let error = log.error { Text(error).foregroundStyle(.red) }
                }.padding(16).glide(move).glide(hints).glide(result?.id)
            } else {
                ContentUnavailableView("Position unavailable",systemImage:"exclamationmark.triangle",description:Text("The course line could not be replayed."))
                Button("Skip position", action:next)
            }
        }
        .onChange(of:move) { reason = "" }
        .onAppear { if choices.isEmpty { choices = item.choices.shuffled() } }
        .onDisappear {
            if hints > 0 && result == nil {
                _ = log.record(item,move:"",reason:"",hints:hints,started:start,exposed:exposed)
            }
        }
    }

    private func hint(_ uci: String) -> String {
        if let clue=item.clue, let branch=item.branch {
            switch hints {
            case 1: return branch.plan(black:item.black)
            case 2: return clue
            case 3: return "Look at the highlighted square, \(uci.dropFirst(2).prefix(2))."
            case 4: return "Look for a move from \(uci.prefix(2)) to \(uci.dropFirst(2).prefix(2))."
            default: return "Example · \(item.answer)"
            }
        }
        switch hints {
        case 1: return "Check both kings first. Which checks and captures would your opponent have?"
        case 2: return "Look at \(uci.dropFirst(2).prefix(2))."
        case 3: return item.answer.contains("x") ? "Calculate a capture and a possible recapture." : item.answer.contains("#") ? "Look for a check that covers every escape." : "Compare how your pieces could reach the target square."
        case 4: return "Move the piece on \(uci.prefix(2))."
        default: return "Course move · \(item.answer)"
        }
    }
    @ViewBuilder private func feedback(_ record: Attempt) -> some View {
        VStack(alignment:.leading, spacing:8) {
            Text("\(record.outcome) · \(record.assisted ? "Assisted" : "Independent")").font(.headline).foregroundStyle(Color.sage)
            Text("You played \(record.move) · Example \(item.answer)")
            if record.outcome == "Alternative" {
                Text("That move is legal. This review compares your idea with one example. The engine checks your move separately.")
            } else if record.move != item.answer {
                Text("Course feedback describes the example move. The engine checks your move separately.")
            }
            Text(item.feedback)
            Text("Review \(record.due.formatted(date:.abbreviated,time:.shortened))").font(.footnote)
            Button(nextTitle,action:next).buttonStyle(PaperButton()).controlSize(.large)
        }
    }
}

struct TrainingView: View {
    @EnvironmentObject var log: TrainingLog
    @State private var selection: String
    @State private var skill = "Recall"
    @State private var side = "Either"
    @State private var branch: GambitBranch = .declined
    @State private var active: Drill?
    @State private var shown = UUID()
    init(course: String? = nil, initialSkill:String = "Recall", defense:GambitBranch = .declined) {
        _branch = State(initialValue:defense)
        _skill = State(initialValue:initialSkill)
        _selection = State(initialValue:Course.all.first(where: { $0.title == course })?.title ?? Course.all.first?.title ?? "")
    }

    private var pool: [Drill] {
        guard let current = Course.all.first(where: { $0.title == selection }) else { return [] }
        let deck = selection == Gambit.title ? Gambit.deck(skill,branch:branch) : Drill.deck(for: current, skill:skill)
        return deck.filter { side == "Either" || ($0.black ? "Black":"White") == side }
    }
    private func choose() {
        let options = pool.filter { $0.id != active?.id }
        let latest = log.queue
        let seen = Set(latest.map { log.key($0.item) })
        let due = latest.filter { log.deadline($0) <= Date() }.compactMap { entry in
            options.first { log.key($0) == log.key(entry.item) }
        }.first
        let fresh = options.filter { !seen.contains(log.key($0)) }
        if selection == Gambit.title {
            let cards = pool
            let index = cards.firstIndex(where: { $0.id == active?.id }).map { $0 + 1 } ?? 0
            let following: Drill? = cards.isEmpty ? nil : cards[index % cards.count]
            active = due ?? fresh.first ?? following
        } else {
            active = due ?? fresh.randomElement() ?? options.randomElement() ?? pool.first
        }
        shown = UUID()
    }
    var body: some View {
        Group {
            if let active {
                PracticeRound(item:active,next:choose,nextTitle:pool.count > 1 ? "Next position" : "Try again").id(shown)
                    .toolbar { Button("Setup") { self.active = nil } }
            } else {
                Chapter {
                    Section("Choose your opening") {
                        Picker("Course",selection:$selection) {
                            ForEach(Course.all,id:\.title) { Text($0.title).tag($0.title) }
                        }
                        Picker("Play as",selection:$side) {
                            ForEach(["Either","White","Black"],id:\.self) { Text($0).tag($0) }
                        }.pickerStyle(.segmented)
                    }
                    if selection == Gambit.title {
                        Section("Choose a defense") {
                            Picker("Defense",selection:$branch) {
                                ForEach(GambitBranch.allCases,id:\.self){ defense in Text(defense.rawValue).tag(defense) }
                            }.pickerStyle(.segmented)
                            VStack(alignment:.leading,spacing:8) {
                                Text("1. d4 d5  2. c4 "+branch.move).font(.headline)
                                if side != "Black" { Text("White · "+branch.plan(black:false)) }
                                if side != "White" { Text("Black · "+branch.plan(black:true)) }
                            }.font(.subheadline).foregroundStyle(Color.ink).glide(branch)
                        }
                    }
                    Section("What do you want to practice?") {
                        ForEach(["Recall","Reason","Adapt","Transfer"],id:\.self) { mode in
                            Button { skill = mode } label: {
                                HStack {
                                    VStack(alignment:.leading) {
                                        Text(["Recall":"Remember the line","Reason":"Explain your move","Adapt":"Handle a surprise","Transfer":"Try a new position"][mode] ?? mode).font(.headline).foregroundStyle(Color.primary)
                                        Text(description(mode)).font(.subheadline).foregroundStyle(Color.captionInk).multilineTextAlignment(.leading)
                                    }
                                    Spacer()
                                    if skill == mode { Image(systemName:"checkmark") }
                                }.frame(minHeight:44)
                            }.accessibilityAddTraits(skill == mode ? .isSelected : [])
                        }
                    }
                    Section {
                        Label("Select a move, then tap Submit.",systemImage:"hand.tap").font(.subheadline).foregroundStyle(Color.captionInk)
                    } footer: {
                        Text(pool.isEmpty ? "No position for this side. Select Either to continue." : "\(pool.count) available · Due positions first, then new examples. Draft course material.")
                    }
                    if let error = log.error { Text(error).foregroundStyle(.red) }
                }
            }
        }.glide(skill).glide(side).glide(shown).safeAreaInset(edge:.bottom){
            if active == nil {
                Button(action:choose){Text("Start practice").frame(maxWidth:.infinity)}
                    .buttonStyle(PaperButton()).controlSize(.large).disabled(pool.isEmpty)
                    .padding(.horizontal).padding(.vertical,8).background(Color.paper.opacity(0.97))
            }
        }.folio().navigationTitle(active == nil ? "Opening practice" : skill).navigationBarTitleDisplayMode(.inline)
    }
    private func description(_ mode: String) -> String {
        switch mode {
        case "Recall": return "Find the next move in the course line."
        case "Reason": return "Choose a move and explain its purpose."
        case "Adapt": return "Respond to a different continuation."
        default: return "Try the idea in a related position."
        }
    }
}

struct DiagnosticView: View {
    @EnvironmentObject var log: TrainingLog
    let done: () -> Void
    @State private var index = 0
    var body: some View {
        VStack {
            HStack {
                Text("Starting check · \(index+1) of \(Drill.checks.count)").font(.headline)
                Spacer()
                Button("Skip",action:done).frame(minHeight:44)
            }.padding(.horizontal)
            ProgressView(value:Double(index),total:Double(Drill.checks.count)).padding(.horizontal)
            PracticeRound(item:Drill.checks[index],next:{
                if index+1 == Drill.checks.count { done() }
                else { index += 1 }
            },nextTitle:index+1 == Drill.checks.count ? "Finish" : "Continue").id(index)
        }
    }
}

struct ReviewView: View {
    @EnvironmentObject var log: TrainingLog
    @State private var current: Drill?
    var body: some View {
        Group {
            if let current {
                PracticeRound(item: current,next:{ self.current = nil },nextTitle:"Back to reviews")
                    .toolbar { Button("Queue") { self.current = nil } }
            } else {
                Chapter {
                    if let error = log.error { Text(error).foregroundStyle(.red) }
                    if log.dueCount == 0 {
                        Section {
                            ContentUnavailableView("Nothing due",systemImage:"calendar.badge.checkmark",description:Text("Submitted positions return here for spaced review."))
                            NavigationLink("Try opening practice") { TrainingView() }
                        }
                    }
                    let queue = log.queue
                    section("Due now", Array(queue.prefix(log.dueCount)), true)
                    section("Coming up", Array(queue.dropFirst(log.dueCount)), false)
                }
            }
        }.folio().navigationTitle("Review").navigationBarTitleDisplayMode(.inline)
    }
    @ViewBuilder private func section(_ title: String,_ records: [Attempt],_ due: Bool) -> some View {
        if !records.isEmpty {
            Section(title) {
                ForEach(records) { entry in
                    Button { current = entry.item } label: {
                        HStack {
                            if let pos = entry.item.position {
                                Diagram(fen:pos.fen,flipped:entry.item.black).frame(width:76,height:76).accessibilityHidden(true)
                            }
                            VStack(alignment:.leading,spacing:4) {
                                Text(entry.item.topic).font(.headline)
                                Text("\(entry.item.skill) · \(entry.outcome)").font(.subheadline)
                                Text(log.deadline(entry),style:.relative).font(.caption).foregroundStyle(Color.captionInk)
                            }
                        }
                    }
                    if due { Button("Review tomorrow") { log.snooze(entry) }.buttonStyle(.bordered).accessibilityLabel("Review "+entry.item.course+" tomorrow") }
                }
            }
        }
    }
}

struct MetricsView: View {
    @EnvironmentObject var log: TrainingLog
    @State private var filter = "All"
    @State private var confirm = false
    private var records: [Attempt] { log.attempts.filter { $0.outcome != "Scheduled" && (filter == "All" || $0.item.skill == filter) } }
    var body: some View {
        Chapter {
            if let error = log.error { Text(error).foregroundStyle(.red) }
            Picker("Skill",selection:$filter) {
                ForEach(["All","Diagnostic","Recall","Reason","Adapt","Transfer","Game review"],id:\.self) { Text($0).tag($0) }
            }
            Section {
                summary("Independent",false)
                summary("Assisted",true)
                let scored = records.filter { $0.scored }
                if scored.count < 5 || Set(scored.map(\.session)).count < 2 {
                    Text("Insufficient evidence. Gather five scored attempts over at least two sessions.").foregroundStyle(Color.captionInk)
                } else {
                    Text("\(scored.count) scored attempts across \(Set(scored.map(\.session)).count) sessions.").foregroundStyle(Color.captionInk)
                }
            } header: { Text("Correct / scored") }
              footer: { Text("Alternatives, scheduled items and exposures are excluded. Hints and retries within ten minutes are assisted.") }
            let trend = records.filter { !$0.assisted && $0.scored }.suffix(12)
            if trend.count > 1 {
                Section("Recent independent attempts") {
                    Chart(Array(trend)) { entry in
                        PointMark(x:.value("When",entry.date),y:.value("Result",entry.outcome))
                    }.frame(height:124)
                }
            }
            Section("Practice history") {
                if records.isEmpty { Text("No attempts yet").foregroundStyle(Color.captionInk) }
                ForEach(Array(records.reversed())) { entry in
                    DisclosureGroup {
                        Text(entry.item.prompt)
                        Text("Played \(entry.move.isEmpty ? "—" : entry.move) · Example \(entry.item.answer)")
                        if !entry.reason.isEmpty { Text(entry.reason) }
                        Text(entry.item.feedback)
                        Text("\(entry.hints) hints · \(entry.seconds.formatted(.number.precision(.fractionLength(0)))) seconds")
                        NavigationLink("Try again") { RetryRound(item:entry.item) }
                    } label: {
                        VStack(alignment:.leading,spacing:3) {
                            Text(entry.item.topic).font(.headline)
                            Text("\(entry.item.skill) · \(entry.outcome) · \(entry.assisted ? "Assisted":"Independent")").font(.subheadline)
                            Text(entry.date.formatted()).font(.caption).foregroundStyle(Color.captionInk)
                        }
                    }
                }
            }
            if !log.attempts.isEmpty {
                Button("Clear all practice history",role:.destructive) { confirm = true }
            }
        }.folio().navigationTitle("Practice record")
            .confirmationDialog("Delete every attempt and scheduled review?",isPresented:$confirm,titleVisibility:.visible) {
                Button("Delete all practice history",role:.destructive) { log.attempts = [] }
            }
    }
    private func summary(_ title: String,_ assisted: Bool) -> some View {
        let scored = records.filter { $0.scored && $0.assisted == assisted }
        let correct = scored.filter { $0.outcome == "Correct" }
        return LabeledContent(title,value:scored.isEmpty ? "Not assessed" : "\(correct.count) / \(scored.count)")
    }
}

private struct RetryRound: View {
    @Environment(\.dismiss) var dismiss
    let item: Drill
    var body: some View { PracticeRound(item:item,next:{ dismiss() },nextTitle:"Done",exposed:true) }
}


struct DrillIndex:View {
    @State private var query=""
    var body:some View {
        Section("Tactics & fundamentals") {
            Unroll(text:$query,hint:"Search tactics and drills")
            let matches=Drill.checks.filter { query.isEmpty || ($0.course+" "+$0.prompt+" "+$0.feedback).localizedStandardContains(query) }
            if matches.isEmpty {Text("No drill found. Try mate, capture or castling.").foregroundStyle(Color.captionInk)}
            ForEach(matches){item in
                NavigationLink{ RetryRound(item:item).folio() }label:{
                    ActionRow(item.course,item.prompt,"scope",true)
                }
            }
        }
    }
}
