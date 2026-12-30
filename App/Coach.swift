import SwiftUI
import AVFoundation
import Speech
import CryptoKit

private struct Discussion: Codable, Identifiable {
    var id = UUID()
    let question: String
    let answer: String
    var correction: String?
    var variation: [String] = []
}

private var coachFolder: URL { URL.applicationSupportDirectory.appending(path: "Coach") }

func clearCoachHistory() {
    try? FileManager.default.removeItem(at: coachFolder)
}

// Keep tap and Speech callbacks independent of the UI actor.
private func attachMic(_ input: AVAudioInputNode, request: SFSpeechAudioBufferRecognitionRequest) {
    input.installTap(onBus: 0, bufferSize: 1024, format: nil) { buffer, _ in
        request.append(buffer)
    }
}

@MainActor private final class DeviceVoice: ObservableObject {
    private let player = AVSpeechSynthesizer()
    private var capture: AVAudioEngine?
    private var transcription: SFSpeechRecognitionTask?
    private var request: SFSpeechAudioBufferRecognitionRequest?
    private var generation = UUID()
    @Published var recording = false
    @Published var waiting = false
    @Published var status = ""
    @Published var draft = ""
    @Published var playing = false
    @Published var paused = false

    func end() {
        generation = UUID()
        playing = false
        player.stopSpeaking(at: .immediate)
        paused = false
        if let capture {
            capture.stop()
            capture.inputNode.removeTap(onBus: 0)
            self.capture = nil
        }
        request?.endAudio()
        request = nil
        transcription?.cancel()
        transcription = nil
        recording = false
        waiting = false
        status = ""
        try? AVAudioSession.sharedInstance().setActive(false, options: .notifyOthersOnDeactivation)
    }

    private func speakable(_ text: String) -> String {
        let pieces = ["K":"king","Q":"queen","R":"rook","B":"bishop","N":"knight"]
        var result = text.replacingOccurrences(of:"O-O-O",with:"castle queenside").replacingOccurrences(of:"O-O",with:"castle kingside")
        guard let pattern = try? NSRegularExpression(pattern: #"\b([KQRBN]?)([a-h1-8]?)(x?)([a-h])([1-8])(?:=([QRBN]))?([+#]?)(?![a-zA-Z0-9])"#) else { return result }
        let original = result as NSString
        for match in pattern.matches(in:result, range:NSRange(location:0, length:original.length)).reversed() {
            func token(_ n: Int) -> String {
                let r = match.range(at:n)
                return r.location == NSNotFound ? "" : original.substring(with:r)
            }
            guard let range = Range(match.range,in:result) else { continue }
            let piece = pieces[token(1)] ?? ""
            var spoken = piece
            if !token(2).isEmpty { spoken += " from " + token(2) }
            if token(3) == "x" { spoken += " takes " } else if !piece.isEmpty { spoken += " to " }
            spoken += token(4) + " " + token(5)
            if let promotion = pieces[token(6)] { spoken += " promotes to " + promotion }
            if token(7) == "#" { spoken += " checkmate" } else if token(7) == "+" { spoken += " check" }
            result.replaceSubrange(range,with:spoken)
        }
        return result
    }

    func read(_ text: String) {
        end()
        do {
            let audio = AVAudioSession.sharedInstance()
            try audio.setCategory(.playback, mode: .spokenAudio)
            try audio.setActive(true)
            let utterance = AVSpeechUtterance(string: speakable(text))
            utterance.voice = AVSpeechSynthesisVoice(language: "en-US")
            let rate = Float(UserDefaults.standard.double(forKey: "coachSpeed"))
            utterance.rate = (0.25...0.75).contains(rate) ? rate : 0.47
            player.speak(utterance)
            playing=true
            let id=generation
            Task { [weak self] in
                repeat {
                    try? await Task.sleep(for:.milliseconds(250))
                    guard let self, self.generation==id else {return}
                    if !self.player.isSpeaking && !self.player.isPaused {self.playing=false;return}
                } while true
            }
        } catch { status = "Playback unavailable. Read the text below." }
    }

    func togglePause() {
        if paused {
            paused = !player.continueSpeaking()
        } else {
            paused = player.pauseSpeaking(at: .immediate)
        }
    }

    func listen() {
        end()
        let id = generation
        waiting = true
        status = "Checking on-device speech…"
        Task {
            let authorized: Bool = await withCheckedContinuation { continuation in
                SFSpeechRecognizer.requestAuthorization { continuation.resume(returning: $0 == .authorized) }
            }
            guard id == generation else { return }
            guard authorized, let recognizer = SFSpeechRecognizer(locale: Locale(identifier:"en-US")),
                  recognizer.supportsOnDeviceRecognition, recognizer.isAvailable else {
                waiting = false
                status = "On-device English dictation unavailable. Check Speech Recognition permissions or type below."
                return
            }
            let granted = await AVAudioApplication.requestRecordPermission()
            guard id == generation else { return }
            waiting = false
            guard granted else {
                status = "Microphone access denied. Enable it in Settings or type below."
                return
            }
            do {
                let audio = AVAudioSession.sharedInstance()
                try audio.setCategory(.record, mode: .measurement)
                try audio.setActive(true)
                let engine = AVAudioEngine()
                let format = engine.inputNode.outputFormat(forBus: 0)
                guard format.channelCount > 0, format.sampleRate > 0 else {
                    end()
                    status = "No microphone available. Type below."
                    return
                }
                let stream = SFSpeechAudioBufferRecognitionRequest()
                stream.requiresOnDeviceRecognition = true
                stream.shouldReportPartialResults = true
                stream.contextualStrings = ["Philidor", "Damiano", "en passant", "castling", "knight"]
                request = stream
                capture = engine
                attachMic(engine.inputNode, request: stream)
                try engine.start()
                recording = true
                status = "Listening on device · Tap stop to edit"
                let prefix = draft.isEmpty ? "" : draft + " "
                transcription = recognizer.recognitionTask(with: stream) { [weak self] result, error in
                    let text = result?.bestTranscription.formattedString
                    let final = result?.isFinal ?? false
                    DispatchQueue.main.async {
                        guard let self, self.generation == id else { return }
                        if let text { self.draft = prefix + text }
                        if final || error != nil {
                            self.end()
                            self.status = error == nil ? "Review before sending." : "Dictation stopped. Edit or type below."
                        }
                    }
                }
            } catch {
                end()
                status = "Couldn’t start the microphone. Type below."
            }
        }
    }
}

struct Map64 {
    var cells = [Int: Character]()
    let files = Array("abcdefgh")
    init(_ position: Position) {
        guard let placement = position.fen.split(separator: " ").first else { return }
        var i = 0
        for c in placement where c != "/" {
            if let n = c.wholeNumberValue { i += n } else { cells[i] = c; i += 1 }
        }
    }
    func square(_ i: Int) -> String { "\(files[i % 8])\(8 - i/8)" }
    func pieceName(_ piece: Character) -> String {
        ["p":"pawn","n":"knight","q":"queen","k":"king","r":"rook","b":"bishop"][piece.lowercased()] ?? "piece"
    }
    // Geometric influence only, including pinned pieces.
    func influence(_ i: Int) -> [Int] {
        guard let p = cells[i] else { return [] }
        let kind = p.lowercased()
        let axial = [(1,0),(-1,0),(0,1),(0,-1)]
        let diagonal = [(1,1),(-1,1),(1,-1),(-1,-1)]
        let vectors: [(Int,Int)]
        switch kind {
        case "p": vectors = [(1,p.isUppercase ? -1 : 1),(-1,p.isUppercase ? -1 : 1)]
        case "n": vectors = [(2,1),(2,-1),(-2,1),(-2,-1),(1,2),(-1,2),(1,-2),(-1,-2)]
        case "b": vectors = diagonal
        case "r": vectors = axial
        default: vectors = axial + diagonal
        }
        var result = [Int]()
        for (dx,dy) in vectors {
            var x = i%8 + dx, y = i/8 + dy
            while (0..<8).contains(x) && (0..<8).contains(y) {
                let target = 8*y+x
                result.append(target)
                if cells[target] != nil || "kpn".contains(kind) { break }
                x += dx
                y += dy
            }
        }
        return result.sorted()
    }
    func tradeoff(_ move: Ply) -> String {
        let origin = String(move.uci.prefix(2)), destination = String(move.uci.dropFirst(2).prefix(2))
        guard let target = cells.keys.first(where: { square($0) == destination }),
              let moving = cells[target] else { return "" }
        let home = moving.isUppercase ? 7 : 0
        let side = moving.isUppercase ? "White" : "Black"
        let kind = moving.lowercased()
        let pawns = moving.isUppercase ? 6 : 1
        if kind == "p", let file = origin.first, origin == String(file)+String(8-pawns) {
            let king: Character = moving.isUppercase ? "K" : "k"
            if (file == "f" || file == "d") && cells[home*8 + 4] == king {
                let diagonal = square(home*8+4) + "–" + square((moving.isUppercase ? 4 : 3)*8+(file == "d" ? 1 : 7))
                if file == "f" {
                    return "Moving the f-pawn removes a shield on the \(diagonal) diagonal. Look for checks before relying on the pawn’s defense."
                }
                let bishop: Character = moving.isUppercase ? "B" : "b"
                if cells[home*8+2] == bishop && cells[pawns*8+3] == nil {
                    return "The bishop on \(square(home*8+2)) gains room, but \(side) still needs time to develop it."
                }
            }
            if file == "e" && cells[pawns*8+4] == nil {
                let bishop: Character = moving.isUppercase ? "B" : "b"
                if cells[home*8+5] == bishop {
                    return "This opens a diagonal for the bishop on \(square(home*8+5))."
                }
            }
        }
        if (kind == "b" || kind == "n") && origin.hasSuffix(String(8-home)) && target/8 != home {
            return "This brings a minor piece off the back rank. Check whether it can be chased with tempo."
        }
        if move.san.hasPrefix("O-O") { return "Castling also moves the rook. Compare the pawn cover around the king now." }
        return ""
    }
    func description(_ move: Ply) -> String {
        let target = String(move.uci.dropFirst(2).prefix(2))
        guard let index = cells.keys.first(where: { square($0) == target }),
              let piece = cells[index] else { return move.san }
        var facts = ["\(pieceName(piece).capitalized) from \(move.uci.prefix(2)) to \(target)"]
        for i in influence(index) {
            if let other = cells[i] {
                let verb = piece.isUppercase == other.isUppercase ? "defends" : "attacks"
                facts.append("\(verb) the \(pieceName(other)) on \(square(i))")
            } else if ["d4","e4","d5","e5"].contains(square(i)) {
                facts.append("covers \(square(i))")
            }
        }
        let observation = tradeoff(move)
        return facts.prefix(4).joined(separator: ", ") + "." + (observation.isEmpty ? "" : " " + observation)
    }
}

struct CoachView: View {
    let position: Position
    let previous: Position?
    let last: Ply?
    let note: String
    let lines: [Candidate]
    let context: String
    var opening: String = ""
    let preview: ([String]) -> Void
    let command: (String) -> Void
    let scrollTo: (String) -> Void
    @Environment(\.scenePhase) private var phase
    @StateObject private var voice = DeviceVoice()
    @AppStorage("coachDepth") private var depth = 1
    @AppStorage("coachSpeed") private var speed = 0.47
    @State private var turns = [Discussion]()
    @FocusState private var asking:Bool
    @State private var pending = ""
    @State private var reportID: UUID?
    @State private var correction = ""
    @State private var errorText = ""
    @State private var showPermission = false
    @State private var transcriptVisible = false
    @State private var loaded = ""
    @State private var originalDraft = ""

    private var file: URL {
        let digest = SHA256.hash(data: Data(context.utf8))
        return coachFolder.appending(path: digest.map { String(format:"%02x", $0) }.joined())
    }

    private func load() {
        voice.end()
        voice.draft = ""
        originalDraft = ""
        transcriptVisible = false
        showPermission = false
        turns = []
        pending = ""
        reportID = nil
        errorText = ""
        loaded = context
        if FileManager.default.fileExists(atPath: file.path) {
            do { turns = try JSONDecoder().decode([Discussion].self, from: Data(contentsOf: file)) }
            catch { errorText = "Couldn’t read this conversation. Previous messages preserved." }
        }
    }
    private func save() {
        guard loaded == context, errorText.isEmpty else { return }
        do {
            try FileManager.default.createDirectory(at: coachFolder, withIntermediateDirectories: true)
            try JSONEncoder().encode(turns).write(to: file, options: [.atomic, .completeFileProtection])
        } catch { errorText = "Couldn’t save these messages. Check device storage." }
    }

    private var quick: String {
        if position.terminal { return position.state + ". Return to an earlier position to compare alternatives." }
        if let last { return Map64(position).description(last) }
        let side = position.fen.contains(" w ") ? "White" : "Black"
        return "\(side) to move. Which pieces can influence the center?"
    }
    private func explain(_ level: Int) -> String {
        var facts = note.isEmpty ? [quick] : [note]
        if position.terminal { return quick }
        if let lesson=Teaching.lesson(position,opening:opening),
           let coach=Teaching.teaching(lesson,on:position,compare:level >= 3) {
            if level == 1 {return coach.text}
            if level == 2 {return coach.text+"\n\n"+quick}
            if level == 3 {return coach.text}
            facts=[coach.text]
        } else if !note.isEmpty && level>1 { facts.append(quick) }
        if level >= 2 {
            let forcing = position.moves.filter { $0.san.contains("x") || $0.san.contains("+") || $0.san.contains("#") }
            facts.append("\(position.moves.count) legal moves. " + (forcing.isEmpty ? "No immediate checks or captures." : "Checks or captures include " + forcing.prefix(5).map(\.san).joined(separator:", ") + "."))
        }
        if level >= 3 {
            let board = Map64(position)
            let color = position.fen.contains(" w ")
            let center = ["d4","e4","d5","e5"]
            let covered = Set(board.cells.keys.filter { board.cells[$0]?.isUppercase == color }.flatMap(board.influence).map(board.square))
            let absent = center.filter { !covered.contains($0) }
            facts.append(absent.isEmpty ? "Your pieces cover all four central squares. Can you improve your least active piece without losing control?" : "Your pieces don’t attack \(absent.joined(separator:", ")). Consider whether challenging that space helps more than improving king safety.")
        }
        if level >= 4 {
            if lines.isEmpty { facts.append("Run Analysis to compare engine candidates.") }
            for line in lines.prefix(3) {
                facts.append("Stockfish · White score · depth \(line.depth) · \(line.score) · " + line.san.prefix(level == 4 ? 3 : 8).joined(separator:" "))
            }
        }
        if level >= 5 {
            if let previous, let last {
                let others = previous.moves.filter { $0.uci != last.uci && ($0.san.contains("x") || $0.san.contains("+")) }
                if !others.isEmpty { facts.append("Before \(last.san), compare these legal alternatives at the previous position: " + others.prefix(4).map(\.san).joined(separator:", ") + ".") }
            }
            facts.append("Geometric control includes pinned pieces. Verify recaptures in the line before judging an exchange. A short engine search can miss a deeper resource.")
        }
        return facts.joined(separator:"\n\n")
    }

    private func answer(_ question: String) -> Discussion {
        let text = question.lowercased()
        func reply(_ answer: String, _ path: [String] = []) -> Discussion {
            Discussion(question: question, answer: answer, variation: path)
        }
        let tokens = text.split(whereSeparator: { $0.isWhitespace || "?!.,;".contains($0) }).map(String.init)
        if position.terminal { return reply(quick) }
        let lesson=Teaching.lesson(position,opening:opening,question:text)
        let wantsThreat=["hint","threat","danger","hanging","watch out"].contains(where:{text.contains($0)})
        if wantsThreat, let tip=Teaching.threat(position,last:last,lines:lines) {
            return reply(tip.text,tip.path)
        }
        let asksAboutSquare = ["attack","defend","cover"].contains(where: { text.contains($0) })
        if !asksAboutSquare, let move = position.moves.first(where: { m in
            let san = m.san.lowercased().trimmingCharacters(in: CharacterSet(charactersIn:"+#"))
            return tokens.contains(m.uci) || tokens.contains(san)
        }), let after = position.play(move.uci) {
            if let lesson, let tip=Teaching.teaching(lesson,on:position,move:move,compare:true) {
                return reply(tip.text,tip.path)
            }
            let line = lines.first { $0.uci.first == move.uci }
            var response = "Legal here. " + Map64(after).description(move)
            if let line {
                response += "\nStockfish · depth \(line.depth) · \(line.score) · " + line.san.prefix(6).joined(separator: " ")
            } else {
                response += " Explore the reply to assess its merits. There’s no matching engine line here."
            }
            return reply(response, line?.uci ?? [move.uci])
        }
        if asksAboutSquare {
            let map = Map64(position)
            if let square = (0..<64).first(where: { tokens.contains(map.square($0)) }) {
                let origins = map.cells.keys.sorted().filter { map.influence($0).contains(square) }
                let names = origins.compactMap { i -> String? in
                    guard let p = map.cells[i] else { return nil }
                    return "\(p.isUppercase ? "White" : "Black") \(map.pieceName(p)) on \(map.square(i))"
                }
                if names.isEmpty { return reply("No piece attacks \(map.square(square)) in this position.") }
                return reply("Pieces covering \(map.square(square)) include \(names.joined(separator:", ")). Pinned pieces also count here.")
            }
        }
        if let lesson, !text.contains("engine") && !text.contains("stockfish") {
            let named=lesson.choices.first { option in
                guard let first=option.line.split(separator:" ").first else {return false}
                switch String(first) {
                case "dxc4":return text.contains("accept") || text.contains("take the pawn") || text.contains("capture") || text.contains("take on c4")
                case "c6":return text.contains("slav")
                case "e5":return text.contains("albin")
                default:return false
                }
            }
            let san=named.flatMap { $0.line.split(separator:" ").first.map(String.init) }
            let chosen=position.moves.first{$0.san==san}
            let previousMove=last.map{tokens.contains($0.san.lowercased())} ?? false
            let asks=["why","plan","idea","purpose","instead","alternative","what now","what next","what should","gambit","explain","how","best","play","threat","hint","accept","decline"]
            if named != nil || previousMove || asks.contains(where:{text.contains($0)}) {
                let unknown=tokens.contains{ $0.range(of:#"^[knbrq]?[a-h]?x?[a-h][1-8]$"#,options:.regularExpression) != nil }
                if (!unknown || previousMove || named != nil),let tip=Teaching.teaching(lesson,on:position,move:chosen,compare:true) {
                    return reply(tip.text,tip.path)
                }
            }
        }
        if asksAboutSquare, let tip=Teaching.threat(position,last:last,lines:lines) {return reply(tip.text,tip.path)}
        if let token = tokens.first(where: { $0.range(of: #"^(?:[a-h][1-8])?[a-h][1-8][qrbn]?$|^[knbrq][a-h1-8]?x?[a-h][1-8]$"#, options:.regularExpression) != nil }) {
            let matches = position.moves.filter { String($0.uci.dropFirst(2).prefix(2)) == token }
            if !matches.isEmpty {
                return reply("To reach that square, specify one of these legal moves: " + matches.map(\.san).joined(separator:", ") + ".")
            }
            return reply("I can’t match that notation to a legal move for the current side. Check whose turn it is and whether a piece is pinned.")
        }
        if text.contains("capture") || text.contains("take") {
            let captures = position.moves.filter { $0.san.contains("x") }
            if captures.isEmpty { return reply("There’s no legal capture this turn. Check the path and whether moving would leave your king in check.") }
            return reply("Legal captures include \(captures.prefix(8).map(\.san).joined(separator:", ")). Calculate the recapture before committing.")
        }
        if text.contains("hint") || text.contains("threat") {
            return reply("Look for checks first, then captures. Which of your pieces would be left undefended after your intended move?\n\n" + quick)
        }
        if text.contains("alternat") || text.contains("best") || text.contains("engine") || text.contains("instead") {
            return reply(explain(max(4, depth)), lines.first?.uci ?? [])
        }
        if text.contains("deeper") || text.contains("detail") {
            return reply(explain(min(5, depth+1)))
        }
        if ["why", "change", "explain", "plan", "idea", "purpose", "position", "move", "what now"].contains(where: { text.contains($0) }) {
            return reply(explain(max(2, depth)))
        }
        return reply("I can check legal moves, captures and square control offline. Try “What changed?”, “What attacks e5?” or enter a move from this position.")
    }

    private func submit() {
        let text = voice.draft.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !text.isEmpty, loaded == context else { return }
        voice.end()
        let commands = ["back":"back", "go back":"back", "previous":"back", "next":"next",
                        "return":"return", "return lesson":"return", "return to lesson":"return",
                        "save position":"save", "save":"save", "analysis":"analysis",
                        "show analysis":"analysis", "show alternatives":"analysis"]
        let normalized = text.lowercased().trimmingCharacters(in: .punctuationCharacters)
        if let action = commands[normalized] {
            pending = action
            return
        }
        asking=false
        turns.append(answer(text))
        voice.draft = ""
        save()
        let originalContext=context
        Task { @MainActor in
            try? await Task.sleep(for:.milliseconds(350))
            if context == originalContext && !asking {scrollTo("answer")}
        }
    }

    private var controls: some View {
        HStack {
            Menu {
                Picker("Detail", selection: $depth) {
                    Text("1 · Quick").tag(1)
                    Text("2 · Mechanics").tag(2)
                    Text("3 · Planning").tag(3)
                    Text("4 · Alternatives").tag(4)
                    Text("5 · Deep study").tag(5)
                }
                Picker("Speaking rate", selection: $speed) {
                    Text("Slower").tag(0.38)
                    Text("Standard").tag(0.47)
                    Text("Faster").tag(0.55)
                }
                Button("Clear this conversation", role: .destructive) { pending = "clear" }
            } label: {
                Label(["Quick","Mechanics","Planning","Alternatives","Deep study"][min(4,max(0,depth-1))], systemImage: "slider.horizontal.3")
                    .font(.subheadline.weight(.medium))
                    .frame(minHeight:44)
            }
            Spacer()
            if !voice.playing && !turns.isEmpty { Button {
                voice.read(turns.last?.answer ?? explain(depth))
            } label: {
                Label("Listen",systemImage:"speaker.wave.2").frame(minHeight:44)
            }.accessibilityLabel("Read latest answer")
            } else if voice.playing {
            Button { voice.togglePause() } label: {
                Image(systemName:voice.paused ? "play.fill" : "pause.fill").frame(width:44,height:44)
            }.accessibilityLabel(voice.paused ? "Resume speech" : "Pause speech")
            Button { voice.end() } label: {
                Image(systemName:"stop.fill").frame(width:44,height:44)
            }.accessibilityLabel("Stop speech")
            }
        }.buttonStyle(.borderless)
    }

    private var compose: some View {
        VStack(alignment:.leading, spacing:6) {
            if !voice.status.isEmpty {
                Text(voice.status).font(.footnote).foregroundStyle(voice.recording ? Color.red : Color.secondary)
            }
            HStack(spacing:4) {
                TextField("Ask about this position", text: $voice.draft, prompt:Text("Ask about this position").foregroundColor(.captionInk), axis: .vertical).focused($asking)
                    .textFieldStyle(.roundedBorder)
                    .lineLimit(1...5)
                    .disabled(voice.recording)
                Button {
                    if voice.recording || voice.waiting { voice.end() }
                    else {
                        originalDraft = voice.draft
                        if SFSpeechRecognizer.authorizationStatus() == .notDetermined || AVAudioApplication.shared.recordPermission == .undetermined {
                            showPermission = true
                        } else { voice.listen() }
                    }
                } label: {
                    Image(systemName:voice.recording || voice.waiting ? "stop.circle.fill" : "mic")
                        .foregroundStyle(voice.recording ? Color.red : Color.sage)
                        .frame(width:44,height:44)
                }.accessibilityLabel(voice.recording || voice.waiting ? "Stop dictation" : "Dictate on this device")
                Button(action: submit) {
                    Group { if voice.waiting || loaded != context { ProgressView() } else { Image(systemName:"arrow.up.circle.fill").font(.title) } }.frame(width:44,height:44)
                }.disabled(voice.recording || voice.waiting || voice.draft.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                    .accessibilityLabel("Send question")
            }.buttonStyle(.borderless)
            if voice.recording || voice.waiting {
                Button("Cancel dictation") {
                    voice.end()
                    voice.draft = originalDraft
                }
            }
        }
    }

    private func turnView(_ turn: Discussion) -> some View {
        VStack(alignment:.leading, spacing:6) {
            Text(turn.question).font(.subheadline.bold()).foregroundStyle(Color.sage)
            CoachReply(answer:turn.answer,moves:turn.variation,position:position,preview:preview,ask:{scrollTo("question");asking=true})
            HStack {
                Spacer()
                Button(turn.correction == nil ? "Report" : "Edit report") {
                    correction = turn.correction ?? ""
                    reportID = turn.id
                }
            }.font(.footnote).buttonStyle(.borderless)
        }.padding(.vertical,4)
    }

    private var evidence: some View {
        VStack(alignment:.leading, spacing:8) {
            HStack{
                Image(systemName:"lightbulb.fill").foregroundStyle(Color.sage)
                Text(last == nil ? "The idea" : "After "+(last?.san ?? "")).font(.system(.title3,design:.serif).bold())
                Spacer()
                Button{voice.read(explain(depth))}label:{Image(systemName:"speaker.wave.2").frame(width:44,height:44)}.accessibilityLabel("Listen to explanation")
            }
            Text(explain(depth)).contentTransition(.opacity).glide(context).glide(depth).lineSpacing(3).textSelection(.enabled)
            if depth >= 4 && !lines.isEmpty {
                Menu("Preview a line",systemImage:"arrow.triangle.branch") {
                    Group {
                        ForEach(lines.indices, id:\.self) { i in
                            if let san = lines[i].san.first {
                                Button("Preview \(san)") { preview(lines[i].uci) }.buttonStyle(.bordered)
                            }
                        }
                    }
                }
            }
        }
    }

    private var content: some View {
        VStack(alignment: .leading, spacing: 8) {
            evidence
            compose.id("question")
            controls.glide(voice.playing)
            if loaded == context {
                if !errorText.isEmpty { Text(errorText).font(.footnote).foregroundStyle(.red) }
                if let latest = turns.last {
                    turnView(latest).id("answer")
                    if turns.count > 1 {
                        DisclosureGroup("Earlier questions (\(turns.count - 1))", isExpanded: $transcriptVisible) {
                            LazyVStack(alignment: .leading) {
                                ForEach(Array(turns.dropLast().reversed())) { turn in turnView(turn) }
                            }
                        }
                    }
                }
            }
        }.frame(maxWidth: .infinity, alignment: .leading)
    }

    var body: some View {
        content
            .onChange(of: context, initial:true) { _, _ in load() }
            .onChange(of: phase) { _, state in if state == .background || (state == .inactive && !voice.waiting) { voice.end() } }
            .onDisappear { voice.end() }
            .onReceive(NotificationCenter.default.publisher(for: AVAudioSession.interruptionNotification)) { _ in voice.end() }
            .alert("On-device dictation", isPresented: $showPermission) {
                Button("Continue") { voice.listen() }
                Button("Cancel", role: .cancel) {}
            } message: {
                Text("Allow the microphone and speech recognition to dictate in English. Review the text before sending. Questions are saved locally. Audio is never saved.")
            }
            .alert("Confirm \(pending)", isPresented: Binding(get: { !pending.isEmpty }, set: { if !$0 { pending = "" } })) {
                Button("Confirm") {
                    guard loaded == context else { return }
                    let action = pending
                    pending = ""
                    voice.draft = ""
                    if action == "clear" {
                        turns = []
                        save()
                    } else if !action.isEmpty { command(action) }
                }
                Button("Cancel", role: .cancel) { pending = "" }
            }
            .alert("Report an answer", isPresented: Binding(get: { reportID != nil }, set: { if !$0 { reportID = nil } })) {
                TextField("Describe the issue", text: $correction)
                Button("Save locally") {
                    if let i = turns.firstIndex(where: { $0.id == reportID }) {
                        turns[i].correction = correction
                        save()
                    }
                    reportID = nil
                }
                Button("Cancel", role: .cancel) { reportID = nil }
            } message: { Text("Feedback stays on this device and won’t change the chess rules.") }
    }
}

func verifyCoach() -> Bool {
    guard let start = Position(fen: startFEN),
          let open = start.play("e4")?.play("e5")?.play("Nf3"),
          let defense = open.play("d6"), let weakening = open.play("f6"),
          let d = open.moves.first(where: { $0.san == "d6" }),
          let f = open.moves.first(where: { $0.san == "f6" }) else { return false }
    return Map64(defense).description(d).contains("defends the pawn on e5")
        && Map64(weakening).description(f).contains("e8–h5")
        && Map64(open).influence(45).contains(28)
        && Teaching.verify()
        && Teaching.threat(open,last:nil,lines:[])?.text.contains("e5") == true
}

