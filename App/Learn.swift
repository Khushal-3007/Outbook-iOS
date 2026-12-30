import SwiftUI
import SQLite3

struct Course: Decodable {
    let title, line, overview, bridge, transfer, transferNote: String
    let notes, alternatives, guides: [String]
    let concept: Int
    static let all: [Course] = {
        guard let url = Bundle.main.url(forResource: "Courses", withExtension: "json"),
              let data = try? Data(contentsOf: url) else { return [] }
        return (try? JSONDecoder().decode([Course].self, from: data)) ?? []
    }()
}

private struct Principle {
    let title, line, body: String
    let requires: Int?
    init(_ title: String, _ line: String, _ body: String, _ requires: Int? = nil) {
        self.title = title; self.line = line; self.body = body; self.requires = requires
    }
    static let all = [
        Principle("Read a move","e4 e5 Nf3","Files run from a to h and ranks from 1 to 8. Nf3 sends a knight to f3. Pawns omit the piece letter. Look for x on captures and + on checks."),
        Principle("Control the center","e4 c5","Watch d4, e4, d5 and e5. Black’s pawn controls d4 from the wing. You can influence a square without occupying it.",0),
        Principle("Develop with purpose","e4 e5 Nf3","The knight comes out with an attack on e5. Before moving it again, ask whether another piece needs a job. A concrete threat can justify a second move.",1),
        Principle("Castle safely","e4 e5 Nf3 Nc6 Bc4 Bc5 O-O","The king moved two squares and the rook came inside. You cannot castle out of check, through check or into check. An attacked rook alone does not prevent it.",2),
        Principle("Remove a defender","e4 e5 Nf3 Nc6 Bb5","The knight on c6 guards e5. White could remove that guard by exchanging the bishop. Calculate Black’s recapture and counterattack before claiming a pawn.",2),
        Principle("Count attackers","e4 e5 Nf3 Nc6 d4 exd4 Nxd4 Bc5","The bishop and knight both attack d4. White’s queen guards it. Count the attackers first, then price each exchange. A queen can be a costly defender.",2),
        Principle("Open a diagonal","d4 d5 Bf4 Nf6 e3","The dark bishop got out before e3 shut its route. The same pawn move opens a path for the light bishop. Trace both diagonals each time a pawn moves.",1),
        Principle("Recognize a pin","e4 e6 d4 d5 Nc3 Bb4","The knight on c3 shields its king from the bishop. It cannot move while that would leave the king in check. A pin to the queen can be broken legally.",6),
        Principle("Challenge a pawn chain","e4 e6 d4 d5 e5 c5","The pawn on d4 supports e5. Black attacks that support with c5. Check whether White can reinforce the chain before committing to an exchange.",1),
        Principle("Find a half-open file","e4 c5 Nf3 d6 d4 cxd4 Nxd4","Black has no c-pawn while White still has one. A black rook could use this file once its path clears. A file only helps if there is a target or entry square.",5),
        Principle("Scan forcing moves","e4 e5 Qh5 Nc6 Bc4","White threatens Qxf7 mate. Black should look at the opponent’s checks and captures first. Try g6 and check whether the queen still has access to f7.",4),
        Principle("Notice a transposition","Nf3 Nf6 g3 g6","Try g3 g6 Nf3 Nf6 from the initial board. The pieces and legal rights match. The path and halfmove clock differ, which can matter for a draw.",0)
    ]
}

private func lessonDiagram(_ line: String) -> some View {
    let end = line.split(separator: " ").reduce(Position(fen: startFEN)) { $0?.play(String($1)) }
    return VStack(alignment: .leading, spacing: 12) {
        if let end {
            Diagram(fen: end.fen, flipped: false).frame(maxWidth:310).boardFinish().frame(maxWidth:.infinity).padding(.vertical,6)
        }
        Text(line).font(.system(.subheadline,design:.rounded).weight(.medium)).foregroundStyle(.secondary)
    }
}

struct LearnView: View {
    let open: (String, String) -> Void
    let practice: (String) -> Void
    @State private var query = ""
    var basics=false
    var body: some View {
        Chapter {
            Section { Unroll(text:$query,hint:basics ? "Search concepts" : "Search courses") }
            if !basics {
            Section("Opening courses") {
                if Course.all.isEmpty { Text("Course pack unavailable.") }
                ForEach(Course.all.filter { query.isEmpty || $0.title.localizedStandardContains(query) || $0.line.localizedStandardContains(query) }, id: \.title) { c in
                    NavigationLink {
                        CoursePage(course: c, open: open, practice: practice)
                    } label: {
                        VStack(alignment: .leading, spacing: 6) {
                            Text(c.title).font(.system(.title2,design:.serif))
                            Text(c.line).font(.subheadline.monospacedDigit()).lineLimit(1).foregroundStyle(Color.sage)
                            Text(c.overview).font(.subheadline).foregroundStyle(.secondary).lineLimit(2)
                        }.padding(.vertical, 4)
                    }
                }
            }
            }
            if basics{
            Section("Chess basics") {
                ForEach(Principle.all.filter { query.isEmpty || $0.title.localizedStandardContains(query) || $0.body.localizedStandardContains(query) }, id: \.title) { idea in
                    NavigationLink { PrinciplePage(idea:idea,open:open) } label:{HStack{Text(idea.title);Spacer();Image(systemName:"arrow.up.right")}}
                }
            }
            }
            Section {
                Text("Original lessons · Move legality checked. Independent teaching review pending.")

            }.font(.footnote).foregroundStyle(.secondary)
        }
        .navigationTitle(basics ? "Chess basics" : "Opening courses")
        .folio()
    }
}

private struct PrinciplePage: View {
    let idea: Principle
    let open: (String, String) -> Void
    var body: some View {
        Chapter {
            lessonDiagram(idea.line)
            Text(idea.body)
            Button("Try on the board") { open(idea.title, idea.line) }
            if let index = idea.requires {
                Section("Before this") {
                    NavigationLink(Principle.all[index].title) { PrinciplePage(idea: Principle.all[index], open: open) }
                }
            }
        }.folio().navigationTitle(idea.title).navigationBarTitleDisplayMode(.inline)
    }
}

struct CoursePage: View {
    let course: Course
    let open: (String,String)->Void
    let practice: (String)->Void
    @State private var rows=[BookEntry]()
    var body:some View {
        List {
            if course.title == Gambit.title {
                Section("Practice both sides") {
                    ForEach(GambitBranch.allCases,id: \.rawValue){branch in
                        NavigationLink { TrainingView(course:course.title,defense:branch) } label:{
                            VStack(alignment:.leading,spacing:6){
                                Text(branch.rawValue).font(.headline)
                                Text("1. d4 d5  2. c4 "+branch.move)
                            }
                        }
                    }
                }
            }
            NavigationLink("Guided lesson"){ GuidedCourse(course:course,open:open,practice:practice) }
            Section("Variations"){
                ForEach(rows){entry in
                    Button {open(entry.name,entry.line)} label:{
                        VStack(alignment:.leading,spacing:4){
                            Text(entry.name).font(.headline)
                            Text(entry.san).lineLimit(2).foregroundStyle(Color.captionInk)
                        }
                    }
                }
                NavigationLink("Search the full catalog"){CatalogList(initial:course.title,open:open,practice:practice)}
            }
        }.folio().navigationTitle(course.title).task {
            let title=course.title
            rows=await Task.detached {
                BookEntry.read().filter{$0.name.hasPrefix(title) || (title=="London System" && $0.name.contains(title))}.sorted{$0.uci.count<$1.uci.count}
            }.value
        }
    }
}
private struct GuidedCourse: View {
    let course: Course
    let open: (String, String) -> Void
    let practice: (String) -> Void
    var body: some View {
        Chapter {
            Section {
                Text(course.overview).font(.system(.title3,design:.serif)).lineSpacing(3)
                lessonDiagram(course.line)

            } header: { Text("Walkthrough · about 5 min") }
            Section("Key concept") {
                let idea = Principle.all[course.concept]
                NavigationLink { PrinciplePage(idea:idea,open:open) } label:{HStack{Text(idea.title);Spacer();Image(systemName:"arrow.up.right")}}
            }
            Section("Other lines") {
                ForEach(course.alternatives.indices, id: \.self) { i in
                    Button {
                        open(course.title + " · \(i + 1)", course.alternatives[i])
                    } label: {
                        VStack(alignment: .leading, spacing: 6) {
                            if i == 2 { Text("Side line").font(.caption.bold()) }
                            Text(course.alternatives[i]).font(.body.monospaced())
                            Text(course.guides[i]).font(.subheadline).foregroundStyle(.secondary)
                        }.padding(.vertical, 5)
                    }
                }
            }
            Section("Into the middlegame") { Text(course.bridge) }
            Section { NavigationLink("Related openings") { CatalogList(initial: course.title, open: open, practice: practice) } }
        }
        .folio().navigationTitle(course.title).navigationBarTitleDisplayMode(.inline)
        .safeAreaInset(edge:.bottom){
            HStack(spacing:12){
                Button("Practice"){practice(course.title)}.buttonStyle(.bordered)
                Button{open(course.title,course.line)}label:{Text("Study line").frame(maxWidth:.infinity)}.buttonStyle(PaperButton())
            }.controlSize(.large).padding(.horizontal).padding(.vertical,10).background(Color.paper.opacity(0.97))
        }
    }
}

private struct BookEntry: Identifiable, Sendable {
    let id, eco, name, san, uci, position: String
    var line: String { san.split(separator: " ").filter { !$0.hasSuffix(".") }.joined(separator: " ") }
    var next: String { uci.split(separator: " ").count.isMultiple(of: 2) ? "White" : "Black" }
    static func read() -> [BookEntry] {
        var db: OpaquePointer?, statement: OpaquePointer?
        defer { sqlite3_finalize(statement); sqlite3_close(db) }
        guard let url = Bundle.main.url(forResource: "openings", withExtension: "sqlite"),
              sqlite3_open_v2(url.path, &db, SQLITE_OPEN_READONLY, nil) == SQLITE_OK,
              sqlite3_prepare_v2(db, "SELECT id,eco,name,san,uci,position FROM book ORDER BY name COLLATE NOCASE", -1, &statement, nil) == SQLITE_OK else { return [] }
        var rows: [BookEntry] = []
        while sqlite3_step(statement) == SQLITE_ROW {
            func col(_ index: Int32) -> String { String(cString: sqlite3_column_text(statement, index)) }
            rows.append(BookEntry(id: col(0), eco: col(1), name: col(2), san: col(3), uci: col(4), position: col(5)))
        }
        return rows
    }
}

struct CatalogList: View {
    let open: (String, String) -> Void
    let practice: (String) -> Void
    @State private var term: String
    @State private var rows: [BookEntry] = []
    @State private var ready = false
    @State private var side = "Either"
    @State private var family = "All"
    @State private var limit = 40
    init(initial: String, open: @escaping (String,String) -> Void, practice: @escaping (String) -> Void) {
        _term = State(initialValue: initial)
        self.open = open
        self.practice = practice
    }
    private var matches: [BookEntry] {
        let q = term.trimmingCharacters(in: .whitespacesAndNewlines).replacingOccurrences(of: "’", with: "'")
        let alias = ["spanish":"Ruy Lopez", "giuoco":"Giuoco", "qgd":"Queen's Gambit Declined", "qga":"Queen's Gambit Accepted", "kings indian":"King's Indian", "najdorf":"Najdorf"][q.lowercased()] ?? q
        let key = q.contains("/") ? keyOf(q) : ""
        return rows.filter { row in
            guard (family == "All" || row.eco.hasPrefix(family)), (side == "Either" || row.next == side) else { return false }
            if !key.isEmpty { return key == row.position }
            return q.isEmpty || row.name.localizedStandardContains(alias) || row.eco.localizedCaseInsensitiveContains(q) || row.san.localizedCaseInsensitiveContains(q) || row.uci.localizedCaseInsensitiveContains(q) || row.line.localizedCaseInsensitiveContains(q)
        }
    }
    var body: some View {
        let results = matches
        Chapter {
            Section { Unroll(text:$term,hint:"Name, ECO, moves or FEN",expand:term.isEmpty) }
            Section {
                Picker("ECO family", selection: $family) {
                    ForEach(["All","A","B","C","D","E"], id: \.self) { Text($0) }
                }
                Picker("Next to move", selection: $side) {
                    ForEach(["Either","White","Black"], id: \.self) { Text($0) }
                }
            } footer: { Text("Lichess chess-openings · CC0 · 48a8c0e7\n\(rows.count) offline lines. Search by name, ECO, SAN, UCI or position FEN.") }
            if !ready {
                ForEach(0..<5,id:\.self) { _ in
                    VStack(alignment:.leading,spacing:5) {
                        Text("Opening name").font(.headline)
                        Text("A00 · Opening move sequence").font(.subheadline)
                    }.redacted(reason:.placeholder).accessibilityHidden(true)
                }
            }
            else if rows.isEmpty { Text("Opening catalog unavailable.") }
            else if results.isEmpty {
                ContentUnavailableView.search(text: term)
                Button("Clear filters") { term = ""; side = "Either"; family = "All" }
            } else {
                Section("\(results.count) lines") {
                    ForEach(results.prefix(limit)) { row in
                        NavigationLink {
                            BookPage(row: row, rows: rows, open: open, practice: practice)
                        } label: {
                            VStack(alignment: .leading, spacing: 4) {
                                Text(row.name).font(.headline)
                                Text("\(row.eco) · \(row.san)").font(.subheadline).lineLimit(2).foregroundStyle(.secondary)
                            }
                        }
                    }
                    if results.count > limit { Button("Show more") { limit += 40 } }
                }
            }
        }
        .glide(ready)
        .onChange(of: term) { limit = 40 }
        .folio().navigationTitle("Openings")
        .task {
            guard !ready else { return }
            rows = await Task.detached { BookEntry.read() }.value
            ready = true
        }
    }
}

private struct BookPage: View {
    let row: BookEntry
    let rows: [BookEntry]
    let open: (String, String) -> Void
    let practice: (String) -> Void
    var body: some View {
        let related = rows.filter { $0.uci.hasPrefix(row.uci + " ") }
        Chapter {
            Section(row.eco) {
                Text(row.name).font(.system(.title2,design:.serif).bold())
                Diagram(fen: row.position + " 0 1", flipped: false).frame(maxWidth:310).boardFinish().frame(maxWidth:.infinity).padding(.vertical,6)
                Text(row.san).textSelection(.enabled)
                Button("Explore on the board") { open(row.name, row.line) }
            }
            if let c = Course.all.first(where: { row.name.localizedStandardContains($0.title) }) {
                Section("Related course") {
                    NavigationLink(c.title) { CoursePage(course: c, open: open, practice: practice) }
                }
            }
            Section("Named continuations") {
                if related.isEmpty { Text("No longer line with this move order. Explore legal replies on the board.") }
                ForEach(related) { item in
                    NavigationLink(item.name) { BookPage(row: item, rows: rows, open: open, practice: practice) }
                }
            }
            Section("Source") {
                Text("Lichess chess-openings · CC0 · \(row.id)\nThis entry has no independent teaching review or game statistics.")
            }
        }.folio().navigationTitle("Opening").navigationBarTitleDisplayMode(.inline)
    }
}
