import SwiftUI

private struct EditDraft {
    var board = squares(startFEN)
    var side = "w"
    var castles = Set("KQkq")
    var target = "-"
    var half = "0"
    var full = "1"

    var fen: String {
        var ranks = [String]()
        for r in 0..<8 {
            var rank = ""
            var blanks = 0
            for c in 0..<8 {
                let piece = board[8*r+c]
                if piece == "." { blanks += 1; continue }
                if blanks > 0 { rank += String(blanks); blanks = 0 }
                rank.append(piece)
            }
            if blanks > 0 { rank += String(blanks) }
            ranks.append(rank)
        }
        let flags = castles.isEmpty ? "-" : String("KQkq".filter { castles.contains($0) })
        return [ranks.joined(separator: "/"),side,flags,target,half,full].joined(separator: " ")
    }

    func hasPieces(_ right: Character) -> Bool {
        let king = right.isUppercase ? 60 : 4
        let rook = king + (right.lowercased() == "k" ? 3 : -4)
        return board[king] == (right.isUppercase ? "K" : "k") && board[rook] == (right.isUppercase ? "R" : "r")
    }

    mutating func place(_ piece: Character, at index: Int) {
        board[index] = piece
        castles = castles.filter { hasPieces($0) }
        target = "-"
    }

    mutating func load(_ input: String) -> Bool {
        let fen = input.trimmingCharacters(in: .whitespacesAndNewlines)
        guard fen.utf8.count < 160, !fen.contains("\n"),
              fen.range(of: "[1-8][1-8]", options: .regularExpression, range: fen.startIndex..<(fen.firstIndex(of: " ") ?? fen.endIndex)) == nil,
              Position(fen: fen) != nil else { return false }
        let fields = fen.components(separatedBy: " ")
        guard fields.count == 6 else { return false }
        board = squares(fen)
        side = fields[1]
        castles = Set(fields[2].filter { $0 != "-" })
        target = fields[3]
        half = fields[4]
        full = fields[5]
        return true
    }

    var problem: String? {
        for white in [true,false] {
            let army = board.filter { $0 != "." && $0.isUppercase == white }
            let color = white ? "White" : "Black"
            if army.filter({ $0.lowercased() == "k" }).count != 1 { return "Place exactly one \(color) king." }
            if army.count > 16 || army.filter({ $0.lowercased() == "p" }).count > 8 { return "Check \(color)’s piece and pawn counts." }
        }
        if (board.prefix(8) + board.suffix(8)).contains(where: { $0.lowercased() == "p" }) { return "Move pawns off ranks 1 and 8." }
        guard let h = Int(half), (0...255).contains(h), String(h) == half else { return "Enter a halfmove clock between 0 and 255." }
        guard let f = Int(full), (1...16384).contains(f), String(f) == full else { return "Enter a fullmove number between 1 and 16384." }
        if target != "-" {
            if h != 0 { return "An en passant target requires a halfmove clock of zero." }
            if let i = (0..<64).first(where: { squareName($0) == target }) {
                let offset = side == "w" ? 8 : -8
                if board[i] != "." || board[i+offset] != (side == "w" ? "p" : "P") || board[i-offset] != "." {
                    return "Check the en passant square and the pawn that just advanced two squares."
                }
            }
        }
        guard Position(fen:fen) != nil else { return "Check king safety and promoted material. The player who just moved cannot be in check." }
        return nil
    }
}

struct EditorView: View {
    let open: (String) -> Void
    @State private var draft = EditDraft()
    @State private var tool: Character = "K"
    @State private var flipped = false
    @State private var input = ""
    @State private var inputError = false
    @State private var copied: String?
    @State private var replacing = false
    @State private var blank = false
    @FocusState private var entering: Bool

    private func square(_ name: String) -> Int? {
        (0..<64).first(where: { squareName($0) == name })
    }

    private var board: some View {
        VStack(spacing: 8) {
            HStack {
                Button("Flip", systemImage:"arrow.triangle.2.circlepath") { flipped.toggle() }
                Spacer()
                Menu("Board options",systemImage:"ellipsis.circle"){
                    Button("Reset to start"){blank=false;replacing=true}
                    Button("Clear board",role:.destructive){blank=true;replacing=true}
                }
            }.buttonStyle(.borderless)
            Text("Choose a piece below, then tap a square. Drag to move a piece.").font(.footnote).foregroundStyle(.secondary)
            Diagram(fen: draft.fen, flipped: flipped, tap: { name in
                if let i = square(name) { draft.place(tool, at: i) }
            }, drag: { from, to in
                if let a = square(from), let b = square(to), draft.board[a] != "." {
                    let piece = draft.board[a]
                    draft.place(".", at: a)
                    draft.place(piece, at: b)
                }
            })
            ForEach(["KQRBNP","kqrbnp"], id: \.self) { pieces in
                HStack(spacing: 3) {
                    ForEach(Array(pieces), id: \.self) { piece in
                        Button { tool = piece } label: {
                            Image(uiImage:chessSprites[(piece.isUppercase ? "light" : "dark") + piece.lowercased()] ?? UIImage())
                                .resizable().scaledToFit().frame(maxWidth: .infinity).frame(height: 44)
                                .background(Color.sage.opacity(tool == piece ? 0.4 : 0.09), in: RoundedRectangle(cornerRadius: 8))
                                .overlay { if tool == piece { RoundedRectangle(cornerRadius: 8).stroke(Color.sage, lineWidth: 2) } }
                        }.buttonStyle(.plain).accessibilityLabel(pieceName(piece))
                        .accessibilityAddTraits(tool == piece ? .isSelected : [])
                    }
                }
            }
            HStack {
                Label(tool == "." ? "Erase" : pieceName(tool), systemImage: "hand.tap")
                Spacer()
                Button("Eraser", systemImage: "eraser") { tool = "." }.buttonStyle(.bordered)
            }.font(.subheadline)
            Picker("To move", selection: $draft.side) {
                Text("White to move").tag("w")
                Text("Black to move").tag("b")
            }.pickerStyle(.segmented).onChange(of: draft.side) { old, new in
                if draft.target != "-" && !draft.target.hasSuffix(new == "w" ? "6" : "3") { draft.target = "-" }
            }
        }.padding(.vertical, 6)
    }

    private var settings: some View {
        Group {
            Section("Castling rights") {
                ForEach(Array("KQkq"), id: \.self) { right in
                    let color = right.isUppercase ? "White" : "Black"
                    let wing = right.lowercased() == "k" ? "king" : "queen"
                    Toggle("\(color) · \(wing)side", isOn: Binding(
                        get: { draft.castles.contains(right) },
                        set: { enabled in
                            if enabled { draft.castles.insert(right) } else { draft.castles.remove(right) }
                        }
                    )).disabled(!draft.hasPieces(right))
                }
            }
            Section("Move history") {
                Picker("En passant target", selection: $draft.target) {
                    Text("None").tag("-")
                    ForEach(Array("abcdefgh"), id: \.self) { file in
                        let name = String(file) + (draft.side == "w" ? "6" : "3")
                        Text(name).tag(name)
                    }
                }
                LabeledContent("Halfmove clock") {
                    TextField("0", text: $draft.half).multilineTextAlignment(.trailing).keyboardType(.numberPad).focused($entering)
                }
                LabeledContent("Fullmove number") {
                    TextField("1", text: $draft.full).multilineTextAlignment(.trailing).keyboardType(.numberPad).focused($entering)
                }
            }
        }
    }

    private var notation: some View {
        Section("FEN") {
            Text(draft.fen).font(.footnote.monospaced()).textSelection(.enabled)
            Button(copied == draft.fen ? "Copied" : "Copy current FEN") {
                UIPasteboard.general.string = draft.fen
                copied = draft.fen
            }.disabled(draft.problem != nil)
            TextField("Paste a six-field FEN", text: $input, axis: .vertical)
                .font(.body.monospaced()).textInputAutocapitalization(.never).autocorrectionDisabled().focused($entering)
            if inputError {
                Label("Check all six fields, including king positions, castling rights and counters. The draft is unchanged.",systemImage:"exclamationmark.triangle")
                    .font(.footnote).foregroundStyle(.red)
            }
            Button("Load into editor") {
                entering = false
                inputError = !draft.load(input)
                if !inputError { input = "" }
            }.disabled(input.isEmpty)
        }
    }

    var body: some View {
        Form {
            Section { board.listRowInsets(EdgeInsets(top:0,leading:0,bottom:0,trailing:0)).listRowBackground(Color.clear) }
            settings
            notation
        }
        .glide(tool).scrollContentBackground(.hidden).background(Color.paper).navigationTitle("Position editor").navigationBarTitleDisplayMode(.inline)
        .scrollDismissesKeyboard(.interactively)
        .safeAreaInset(edge: .bottom) {
            VStack(spacing: 6) {
                if let problem = draft.problem {
                    Label(problem, systemImage:"exclamationmark.triangle").font(.footnote)
                }
                if entering {
                    Button("Done") { entering = false }.buttonStyle(.bordered)
                } else {
                    Button("Open new study") {
                        if draft.problem == nil { open(draft.fen) }
                    }.buttonStyle(.borderedProminent).disabled(draft.problem != nil || !input.isEmpty)
                    if !input.isEmpty { Text("Load or clear the pasted FEN first.").font(.caption) }
                }
            }.padding(10).frame(maxWidth:.infinity).background(.regularMaterial)
        }
        .confirmationDialog("Replace this draft?", isPresented: $replacing, titleVisibility: .visible) {
            Button(blank ? "Clear board" : "Reset to start", role: .destructive) {
                draft = EditDraft()
                if blank {
                    draft.board = Array(repeating: Character("."), count: 64)
                    draft.castles = []
                }
                input = ""
                inputError = false
            }
        }
    }
}
