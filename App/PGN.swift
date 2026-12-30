import SwiftUI
import UniformTypeIdentifiers

private let pgnLimit = 20 * 1024 * 1024
private let finalScores = ["1-0", "0-1", "1/2-1/2"]

private struct PGNError: LocalizedError {
    let reason: String
    init(_ reason: String) { self.reason = reason }
    var errorDescription: String? { reason }
}

private struct ParsedGame {
    var study: Study
    var tags: [String:String]
    var score: String

    var matchup: String {
        let white = tags["White"] ?? "White"
        let black = tags["Black"] ?? "Black"
        return String(white.prefix(50)) + " vs " + String(black.prefix(50))
    }
}

private struct PGNReader {
    var remaining: Substring
    var tags = [String:String]()
    var ply = 0
    init(_ raw: String) throws {
        guard raw.utf8.count <= pgnLimit else { throw PGNError("Select one game smaller than 20 MB.") }
        remaining = raw[...]
        if remaining.first == "\u{FEFF}" { remaining.removeFirst() }
    }

    mutating func skip() {
        while remaining.first?.isWhitespace == true { remaining.removeFirst() }
    }

    mutating func headers() throws {
        skip()
        while remaining.first == "[" {
            remaining.removeFirst()
            skip()
            let name = remaining.prefix { $0.isLetter || $0.isNumber || $0 == "_" }
            remaining = remaining[name.endIndex...]
            skip()
            guard !name.isEmpty, remaining.first == "\"" else { throw PGNError("Expected a quoted value for [\(name.prefix(30))].") }
            remaining.removeFirst()
            var value = ""
            while let c = remaining.first, c != "\"" {
                guard !c.isNewline else { throw PGNError("Unclosed tag [\(name.prefix(30))].") }
                remaining.removeFirst()
                if c == "\\" {
                    guard let escaped = remaining.popFirst(), escaped == "\"" || escaped == "\\" else { throw PGNError("Invalid tag escape.") }
                    value.append(escaped)
                } else { value.append(c) }
            }
            guard remaining.popFirst() == "\"" else { throw PGNError("Unclosed tag.") }
            skip()
            guard remaining.popFirst() == "]" else { throw PGNError("Missing closing bracket in PGN header.") }
            guard tags[String(name)] == nil else { throw PGNError("Duplicate PGN tag \(name.prefix(30)).") }
            tags[String(name)] = value
            skip()
        }
    }

    mutating func game(original: String) throws -> ParsedGame {
        try headers()
        if let variant = tags["Variant"], !["standard","normal","chess"].contains(variant.lowercased()) {
            throw PGNError("Only orthodox chess is supported.")
        }
        if let setup = tags["SetUp"], !["0","1"].contains(setup) || (setup == "1") != (tags["FEN"] != nil) {
            throw PGNError("SetUp and FEN tags disagree.")
        }
        guard let root = Position(fen:tags["FEN"] ?? startFEN) else { throw PGNError("Invalid FEN in the game header.") }
        var study = Study(title:"Game", root: root.fen)
        var branchStack = [Int]()
        var canonical = [0]
        var result: String?
        var expectingMove = false
        while true {
            try Task.checkCancellation()
            skip()
            guard let c = remaining.first else { break }
            if c == ";" || c == "{" {
                remaining.removeFirst()
                let comment = remaining.prefix { ch in c == ";" ? !ch.isNewline : ch != "}" }
                remaining = remaining[comment.endIndex...]
                if c == "{", remaining.popFirst() != "}" { throw PGNError("Unclosed comment at ply \(ply).") }
                let i = study.cursor
                if !study.nodes[i].note.isEmpty { study.nodes[i].note += "\n" }
                study.nodes[i].note += String(comment)
                continue
            }
            guard result == nil, c != "[" else { throw PGNError("Import one completed game at a time. Remove text after the result.") }
            if c == "(" {
                guard !expectingMove, let parent = study.nodes[study.cursor].parent else { throw PGNError("Variation lacks a preceding move at ply \(ply).") }
                guard branchStack.count < 128 else { throw PGNError("Split this PGN before importing more than 128 nested variations.") }
                branchStack.append(study.cursor)
                study.cursor = parent
                expectingMove = true
                remaining.removeFirst()
                continue
            }
            if c == ")" {
                guard !expectingMove, let resume = branchStack.popLast() else { throw PGNError("Empty or unmatched variation at ply \(ply).") }
                study.cursor = resume
                remaining.removeFirst()
                continue
            }
            if c == "$" {
                remaining.removeFirst()
                let nag = remaining.prefix { $0.isNumber }
                guard UInt8(nag) != nil else { throw PGNError("Invalid annotation at ply \(ply).") }
                remaining = remaining[nag.endIndex...]
                let i = study.cursor
                study.nodes[i].note += " $" + String(nag)
                continue
            }
            let word = remaining.prefix { !$0.isWhitespace && !"[]{}();$".contains($0) }
            guard !word.isEmpty, word.utf8.count < 96 else { throw PGNError("Unexpected input near ply \(ply + 1).") }
            remaining = remaining[word.endIndex...]
            if finalScores.contains(String(word)) || word == "*" {
                guard branchStack.isEmpty else { throw PGNError("A result appeared inside a variation.") }
                result = String(word)
                continue
            }
            var token = word
            let suffix = token.drop(while: { $0.isNumber })
            if suffix.first == "." { token = suffix.drop(while: { $0 == "." }) }
            if token.isEmpty || token == "e.p." { continue }
            let clean = String(token).trimmingCharacters(in:CharacterSet(charactersIn:"!?")).replacingOccurrences(of:"0",with:"O")
            if clean.isEmpty { continue }
            ply += 1
            guard ply <= 10_000 else { throw PGNError("Split this file into studies of up to 10,000 plies each.") }
            guard study.add(clean) else { throw PGNError("Illegal or unsupported move “\(token)” at ply \(ply), including variations.") }
            if clean != token && (token.last == "!" || token.last == "?") {
                let punctuation = String(token.reversed().prefix { $0 == "!" || $0 == "?" }.reversed())
                let i = study.cursor
                study.nodes[i].note += punctuation
            }
            expectingMove = false
            if branchStack.isEmpty { canonical.append(study.cursor) }
        }
        guard branchStack.isEmpty else { throw PGNError("Unclosed variation after ply \(ply).") }
        guard canonical.count > 1 else { throw PGNError("No moves found. Paste a complete game with its result.") }
        guard let score = result, finalScores.contains(score) else { throw PGNError("Only completed games are supported. A final score is required.") }
        if let header = tags["Result"], header != score { throw PGNError("Header and final score disagree.") }
        study.canonical = canonical
        study.cursor = 0
        study.result = score
        study.originalPGN = original
        return ParsedGame(study:study,tags:tags,score:score)
    }
}

private enum ExportAction {
    case children(Int)
    case move(Int)
    case token(String)
}

extension Study {
    var pgn: String {
        guard let root = nodes.first else { return "" }
        var tags = [String:String]()
        if let originalPGN, var reader = try? PGNReader(originalPGN) {
            try? reader.headers()
            tags = reader.tags
        }
        var end = result
        if let tip = canonical.last, !nodes[tip].children.filter({ !nodes[$0].hidden }).isEmpty {
            end = "*"
        }
        tags["Event"] = tags["Event"] ?? title
        tags["Date"] = tags["Date"] ?? "????.??.??"
        tags["Result"] = end
        if root.fen != startFEN { tags["SetUp"] = "1"; tags["FEN"] = root.fen }
        if let playerSide { tags["OutbookSide"] = playerSide }
        let standard = ["Event","Site","Date","Round","White","Black","Result"]
        let keys = standard + tags.keys.filter { !standard.contains($0) }.sorted()
        let headers = keys.map { key -> String in
            let value = (tags[key] ?? "?").replacingOccurrences(of:"\\",with:"\\\\")
                .replacingOccurrences(of:"\"",with:"\\\"")
                .replacingOccurrences(of:"\n",with:" ").replacingOccurrences(of:"\r",with:" ")
            return "[\(key) \"\(value)\"]"
        }.joined(separator:"\n")
        var words = [String]()
        func appendNote(_ note: String) {
            guard !note.isEmpty else { return }
            let cleaned = note.replacingOccurrences(of:"}",with:")").replacingOccurrences(of:"{",with:"(")
            words.append("{" + cleaned + "}")
        }
        appendNote(root.note)
        var work: [ExportAction] = [.children(0)]
        while let action = work.popLast() {
            switch action {
            case .token(let text): words.append(text)
            case .move(let i):
                let n = nodes[i]
                guard let parent = n.parent, let move = n.ply else { continue }
                let fields = nodes[parent].fen.split(separator:" ")
                guard fields.count == 6 else { continue }
                let number = String(fields[5]) + (fields[1] == "w" ? "." : "...")
                words.append(number + " " + move.san)
                appendNote(n.note)
            case .children(let i):
                let list = nodes[i].children.filter { !nodes[$0].hidden }
                guard let primary = list.first else { continue }
                work.append(.children(primary))
                for sibling in list.dropFirst().reversed() {
                    work.append(.token(")"))
                    work.append(.children(sibling))
                    work.append(.move(sibling))
                    work.append(.token("("))
                }
                work.append(.move(primary))
            }
        }
        words.append(end)
        return headers + "\n\n" + words.joined(separator:" ")
    }
}

struct ImportView: View {
    var existingAction:((UUID)->Void)? = nil
    let open: (Study) -> Void
    @EnvironmentObject private var library: Library
    @State private var text = ""
    @State private var side = ""
    @State private var complete = false
    @State private var showingFile = false
    @State private var parsed: ParsedGame?
    @State private var errorMessage = ""
    @State private var task: Task<Void,Never>?
    @State private var ticket = UUID()

    private func cancel() {
        ticket = UUID()
        task?.cancel()
        task = nil
    }

    private func validate() {
        cancel()
        let current = ticket
        let source = text
        errorMessage = ""
        parsed = nil
        complete = false
        let parser = Task.detached(priority:.userInitiated) { () throws -> ParsedGame in
            var reader = try PGNReader(source)
            return try reader.game(original:source)
        }
        task = Task {
            do {
                let game = try await withTaskCancellationHandler(operation: { try await parser.value }, onCancel: { parser.cancel() })
                guard ticket == current else { return }
                parsed = game
            } catch {
                guard ticket == current else { return }
                errorMessage = error.localizedDescription
            }
            task = nil
        }
    }

    private func selectFile(_ url: URL) {
        cancel()
        let current = ticket
        errorMessage = ""
        parsed = nil
        task = Task {
            do {
                let raw = try await Task.detached(priority:.userInitiated) { () throws -> String in
                    let scoped = url.startAccessingSecurityScopedResource()
                    defer { if scoped { url.stopAccessingSecurityScopedResource() } }
                    let handle = try FileHandle(forReadingFrom:url)
                    defer { try? handle.close() }
                    guard let data = try handle.read(upToCount:pgnLimit+1), data.count <= pgnLimit,
                          let raw = String(data:data,encoding:.utf8) else {
                        throw PGNError("Choose a UTF-8 game file under 20 MB.")
                    }
                    return raw
                }.value
                guard ticket == current else { return }
                text = raw
            } catch {
                guard ticket == current else { return }
                errorMessage = error.localizedDescription
            }
            task = nil
        }
    }

    private func duplicate(_ game: ParsedGame) -> Study? {
        library.all.first { $0.originalPGN == game.study.originalPGN }
    }

    @ViewBuilder private func details(_ game: ParsedGame) -> some View {
        Section("Game preview") {
            Text(game.matchup).font(.headline)
            if let event = game.tags["Event"] { Text(event).font(.subheadline) }
            if let date = game.tags["Date"] { LabeledContent("Date", value:date) }
            LabeledContent("Result", value:game.score)
            LabeledContent("Half-moves", value:String(game.study.canonical.count - 1))
            LabeledContent("Variation moves", value:String(game.study.nodes.count - game.study.canonical.count))
            if let existing = duplicate(game) {
                Text("This PGN is already in your library.").foregroundStyle(.secondary)
                Button("Resume saved review") { if let existingAction {existingAction(existing.id)} else {library.active = existing.id} }
            } else {
                Picker("I played", selection:$side) {
                    Text("Choose").tag("")
                    Text("White").tag("White")
                    Text("Black").tag("Black")
                }.pickerStyle(.segmented)
                Toggle("I confirm this game has ended", isOn:$complete)
                Button("Import and review") {
                    var study = game.study
                    study.title = "\(game.matchup) · \(side) · \(game.score)"
                    study.playerSide = side
                    study.flipped = side == "Black"
                    open(study)
                }.buttonStyle(PaperButton()).controlSize(.large).disabled(!complete || side.isEmpty)
            }
        }
    }

    var body: some View {
        Chapter {
            Section {
                Button { showingFile = true } label: { Label("Choose a PGN file", systemImage:"doc") }
                Text("Or paste PGN text below").font(.subheadline).foregroundStyle(.secondary)
                TextEditor(text:$text)
                    .font(.system(.footnote, design:.monospaced))
                    .autocorrectionDisabled()
                    .textInputAutocapitalization(.never)
                    .frame(minHeight:135,maxHeight:200)
                    .accessibilityLabel("Paste PGN")
                    .disabled(task != nil)
                    .onChange(of:text) { _,_ in parsed = nil; complete = false; errorMessage = ""; side = "" }
                if task != nil {
                    HStack {
                        ProgressView("Checking game")
                        Spacer()
                        Button("Cancel", action:cancel)
                    }
                } else {
                    Button("Check game", action:validate).buttonStyle(PaperButton()).controlSize(.large).disabled(text.isEmpty)
                }
            } header: {
                Text("Paste or open one completed game")
            } footer: {
                Text("Local import only. The original PGN, including player names and notes, stays with this study. Limit 20 MB.")
            }
            if !errorMessage.isEmpty { Text(errorMessage).foregroundStyle(.red) }
            if let parsed { details(parsed) }
        }
        .folio().navigationTitle("Import game")
        .scrollDismissesKeyboard(.interactively)
        .onDisappear { cancel() }
        .fileImporter(isPresented:$showingFile,allowedContentTypes:[.data]) { result in
            do { selectFile(try result.get()) }
            catch { errorMessage = error.localizedDescription }
        }
    }
}

func verifyPGN() -> Bool {
    let input = """
    [Result "1-0"]

    1.e4 e5 2.Nf3 Nc6 (2...d6 {A} 3.d4 exd4 (3...Nf6 $1)) (2...f6) 3.Bc4 1-0
    """
    do {
        var first = try PGNReader(input)
        let initial = try first.game(original:input)
        let exported = initial.study.pgn
        var second = try PGNReader(exported)
        let replay = try second.game(original:exported)
        let fens = initial.study.nodes.map(\.fen).sorted()
        let restored = replay.study.nodes.map(\.fen).sorted()
        return fens.count == 11 && fens == restored && replay.study.canonical.count == 6
            && replay.study.nodes.contains(where:{ $0.note == "A" })
    } catch { return false }
}

