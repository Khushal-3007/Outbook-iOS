import Foundation

/// A lesson is selected by the board, side, castling rights and en passant square.
/// It therefore follows transpositions and never follows the move number alone.
enum Teaching {
    struct Response {
        let text: String
        let path: [String]
    }
    struct Example {
        let line: String
        let why: String
        init(_ line:String, _ why:String) { self.line=line; self.why=why }
    }
    struct Lesson {
        let prefix: String
        let idea: String
        let choices: [Example]
        var paths: [[String]] = []
        init(_ prefix:String, _ idea:String, _ choices:Example...) {
            self.prefix=prefix; self.idea=idea; self.choices=choices
        }
    }

    private static let lessons = [
        Lesson("", "White wants room in the center. Black can fight for the same squares.",
               Example("d4 d5 c4", "White starts with d4. If Black answers d5, c4 attacks that pawn from the side."),
               Example("Nf3 d5 d4", "Nf3 brings a knight out first. White can still play d4 next.")),
        Lesson("d4", "White’s pawn on d4 watches e5. Black can stop White building a big center.",
               Example("d5 c4", "Black plays d5 to control e4. Watch for White’s c4 attacking d5."),
               Example("Nf6 c4", "Nf6 also watches e4 and leaves Black’s d-pawn free to choose a square.")),
        Lesson("d4 d5", "Black’s d5 pawn stops White playing e4 for free.",
               Example("c4 e6", "White can offer c4 to pull that pawn away. Black can keep it on d5 with e6."),
               Example("Nf3 Nf6", "Nf3 protects d4 and brings a knight out, but leaves d5 alone for now.")),
        Lesson("d4 d5 c4", "White offers the c-pawn to draw Black’s d-pawn away from the center.",
               Example("e6 Nc3 Nf6", "Black can play e6 to guard d5. White adds a knight with Nc3, so Black brings out Nf6 to help."),
               Example("dxc4 Nf3 Nf6 e3", "Taking on c4 wins a pawn for now but gives up control of e4. White can play Nf3 and e3 to free the bishop that attacks c4."),
               Example("c6 Nf3", "The Slav uses c6 to guard d5. Black’s c8 bishop stays free, but the knight on b8 loses its usual c6 square."),
               Example("e5 dxe5 d4", "In the Albin, Black offers e5 to push the d-pawn forward. White needs to watch the pawn on d4.")),
        Lesson("d4 d5 c4 e6", "Black has defended d5 but boxed in the bishop on c8.",
               Example("Nc3 Nf6", "White’s Nc3 attacks d5 again. Black’s Nf6 adds a defender and watches e4."),
               Example("cxd5 exd5", "White can trade on d5. Black takes back with the e-pawn, opening a path for the c8 bishop.")),
        Lesson("d4 d5 c4 e6 Nc3", "White now attacks d5 with a pawn and a knight.",
               Example("Nf6 Bg5", "Black’s Nf6 guards d5. Watch for Bg5, which puts the knight in front of the queen."),
               Example("c6 Nf3", "Black can guard d5 with c6 too, but then the b8 knight cannot use c6.")),
        Lesson("d4 d5 c4 e6 Nc3 Nf6", "Black’s knight guards d5. White can make it awkward to move.",
               Example("Bg5 Be7", "White’s Bg5 points through the knight at the queen. Black can put a bishop on e7 to break that line."),
               Example("Nf3 Be7", "Nf3 protects d4 and gets White closer to castling. It leaves the black knight free to move.")),
        Lesson("d4 d5 c4 e6 Nc3 Nf6 Bg5", "The knight on f6 shields Black’s queen. Moving it can expose the queen to White’s bishop.",
               Example("Be7 e3", "Black can play Be7 to block the diagonal. White can then free the other bishop with e3."),
               Example("h6 Bh4", "Black can chase the bishop with h6, but Bh4 keeps the pressure on f6.")),
        Lesson("d4 d5 c4 e6 Nc3 Nf6 Bg5 Be7", "Black has broken the pin and can castle soon.",
               Example("e3 O-O", "White’s e3 guards d4 and frees the f1 bishop. If Black takes on c4 later, that bishop can take back."),
               Example("Nf3 O-O", "Nf3 develops a knight first, but White’s f1 bishop still needs a way out.")),
        Lesson("d4 d5 c4 e6 Nc3 Nf6 Bg5 Be7 e3", "White’s bishop on f1 now has a clear path to c4.",
               Example("O-O Nf3 c5", "Black can castle first. After White develops Nf3, Black can attack the d4 pawn with c5."),
               Example("dxc4 Bxc4", "Taking on c4 lets White win the pawn back while bringing out a bishop.")),
        Lesson("d4 d5 c4 dxc4", "Black accepted the pawn. White can use the space in the center instead of trying to win it back immediately.",
               Example("Nf3 Nf6 e3", "White’s Nf3 guards d4. After Nf6, e3 lets the f1 bishop aim at c4."),
               Example("e3 Nf6 Bxc4", "White can open the bishop’s path right away with e3. After Nf6 the bishop can recover the pawn.")),
        Lesson("d4 d5 c4 dxc4 Nf3", "Black has an extra pawn on c4. Holding it can cost time.",
               Example("Nf6 e3 e6 Bxc4", "Black’s Nf6 watches e4. White can play e3 and recover the pawn after e6."),
               Example("b5 a4", "Black can guard c4 with b5, but White can attack the new pawn with a4.")),
        Lesson("d4 d5 c4 c6", "Black’s c6 pawn protects d5 and leaves the c8 bishop free.",
               Example("Nf3 Nf6", "White can guard d4 with Nf3. Black can develop the other knight to f6."),
               Example("cxd5 cxd5", "White can trade straight away. Black takes back with the c-pawn and keeps a pawn in the center.")),
        Lesson("d4 d5 c4 c6 Nf3", "White has protected d4. Black can bring out a piece instead of making another pawn move.",
               Example("Nf6 Nc3", "Black’s Nf6 guards d5, and White’s Nc3 attacks it again."),
               Example("dxc4 e3", "Taking on c4 opens the center. White can play e3 to attack c4 with the bishop.")),
        Lesson("d4 d5 c4 e5", "Instead of defending d5, Black attacks White’s d4 pawn.",
               Example("dxe5 d4", "White can take e5. Black can push d4 to take away c3 from White’s knight."),
               Example("e3 exd4 exd4", "White can protect d4 with e3. After a trade, White still has a pawn on d4.")),
        Lesson("d4 d5 c4 e5 dxe5", "White’s pawn has left d4. Black can use that space.",
               Example("d4 Nf3", "Black’s d4 pawn controls c3 and e3. White can develop Nf3 to attack it."),
               Example("Nc6 Nf3", "Nc6 attacks the pawn on e5, but White can guard it with Nf3."))
    ]

    private static func replay(_ line:String, from start:Position) -> (Position,[String])? {
        var board=start, moves=[String]()
        for token in line.split(separator:" ") {
            guard let move=board.moves.first(where:{$0.san == String(token)}),
                  let next=board.play(move.uci) else { return nil }
            moves.append(move.uci)
            board=next
        }
        return (board,moves)
    }

    private static let book: [String:Lesson] = {
        guard let start=Position(fen:startFEN) else { return [:] }
        var entries=[String:Lesson]()
        for var lesson in lessons {
            guard let (position,_)=replay(lesson.prefix,from:start) else {continue}
            let paths=lesson.choices.compactMap { replay($0.line,from:position)?.1 }
            guard paths.count == lesson.choices.count else {continue}
            lesson.paths=paths
            entries[keyOf(position.fen)]=lesson
        }
        return entries
    }()

    static func lesson(_ board:Position, opening:String, question:String = "") -> Lesson? {
        guard !board.terminal, let item=book[keyOf(board.fen)] else {return nil}
        if ["","d4","d4 d5"].contains(item.prefix) {
            let topic=(opening+" "+question).lowercased().replacingOccurrences(of:"’",with:"'")
            guard topic.contains("queen's gambit") || topic.contains("queens gambit") || topic.contains("queen gambit") else {return nil}
        }
        return item
    }

    static func teaching(_ lesson:Lesson, on board:Position, move:Ply? = nil, compare:Bool) -> Response? {
        // Most renders (including dictation updates) reuse the verified book.
        // Replay when clock fields differ enough to end a continuation early.
        let fields=board.fen.split(separator:" ")
        let closeToDraw=(Int(fields[4]) ?? 0) >= 145 || (Int(fields[5]) ?? 0) >= 16380
        let options=zip(lesson.choices,lesson.paths).filter { pair in
            guard let first=pair.1.first,board.moves.contains(where:{$0.uci == first}) else {return false}
            return !closeToDraw || replay(pair.0.line,from:board) != nil
        }
        guard let choice=options.first(where:{move == nil || $0.1.first == move?.uci}) else {return nil}
        var text=lesson.idea+" "+choice.0.why
        if compare, let other=options.first(where:{$0.1.first != choice.1.first}) {
            text+="\n\n"+other.0.why
        }
        return Response(text:text,path:choice.1)
    }

    static func verify() -> Bool {
        guard book.count == lessons.count, let initial=Position(fen:startFEN),
              let (black,_)=replay("d4 d5 c4",from:initial),
              let item=lesson(black,opening:""),
              let accepted=black.moves.first(where:{$0.san=="dxc4"}),
              let answer=teaching(item,on:black,move:accepted,compare:true)
        else { return false }
        return answer.path.first == accepted.uci && lesson(initial,opening:"Italian Game") == nil
    }
}
extension Teaching {
    /// Show a threat through an actual reply to a move. No imaginary pass
    /// or geometric attack by a pinned piece is treated as a legal capture.
    static func threat(_ board: Position, last: Ply?, lines: [Candidate]) -> Response? {
        guard !board.terminal else {return nil}
        let side=board.white ? "White" : "Black"
        let rival=board.white ? "Black" : "White"
        let preferred=lines.first?.uci.first
        let ordered=board.moves.filter{$0.uci==preferred}+board.moves.filter{$0.uci != preferred}
        if let mate=ordered.first(where:{$0.san.contains("#")}), board.play(mate.uci)?.state=="Checkmate" {
            return Response(text:"\(side) can finish now. \(mate.san) checks the king and leaves no legal escape.",path:[mate.uci])
        }
        if board.state=="Check", let move=ordered.first, board.play(move.uci) != nil {
            let how=move.san.contains("x") ? "captures a piece and ends the check" : move.san.hasPrefix("K") ? "moves the king out of danger" : "blocks the check"
            return Response(text:"\(side)’s king is in check. One legal answer is \(move.san). It \(how).",path:[move.uci])
        }
        let map=Map64(board)
        let values=["q":9,"r":5,"b":3,"n":3,"p":1]
        let targets=map.cells.keys.filter { i in
            guard let piece=map.cells[i] else {return false}
            return piece.isUppercase == board.white && piece.lowercased() != "k"
        }.sorted { a,b in
            let av=values[map.cells[a]?.lowercased() ?? ""] ?? 0
            let bv=values[map.cells[b]?.lowercased() ?? ""] ?? 0
            return av==bv ? a<b : av>bv
        }
        let attackers=map.cells.keys.filter{map.cells[$0]?.isUppercase != board.white}.sorted()
        let lastSquare=last.map{String($0.uci.dropFirst(2).prefix(2))}
        let active=attackers.filter{map.square($0)==lastSquare}
        let others=attackers.filter{map.square($0) != lastSquare}
        let trials=ordered.prefix(8).compactMap{ move -> (Ply,Position)? in
            guard let after=board.play(move.uci) else {return nil}
            return (move,after)
        }
        for (move,after) in trials {
            if let mate=after.moves.first(where:{$0.san.contains("#")}), after.play(mate.uci)?.state=="Checkmate" {
                return Response(text:"Watch the king. If \(side) plays \(move.san), \(rival) can give checkmate with \(mate.san). Look for a move that stops that check.",path:[move.uci,mate.uci])
            }
        }
        for origin in active+others {
            guard let piece=map.cells[origin] else {continue}
            let influence=map.influence(origin)
            for target in targets where influence.contains(target) {
                guard let victim=map.cells[target] else {continue}
                let square=map.square(target)
                for (move,after) in trials where !move.uci.hasPrefix(square) {
                    guard let attack=after.moves.first(where:{$0.uci.hasPrefix(map.square(origin)+square) && $0.san.contains("x")}),
                          let captured=after.play(attack.uci) else {continue}
                    var path=[move.uci,attack.uci]
                    var text="\(rival)’s \(map.pieceName(piece)) on \(map.square(origin)) attacks the \(map.pieceName(victim)) on \(square). After \(move.san), \(rival) can play \(attack.san)."
                    if let back=captured.moves.first(where:{$0.san.contains("x") && String($0.uci.dropFirst(2).prefix(2))==square}), captured.play(back.uci) != nil {
                        text+=" \(side) can take back with \(back.san). Compare the pieces being traded."
                        path.append(back.uci)
                    } else {
                        text+=" \(side) cannot take back on \(square) immediately. Look for a way to move or guard the \(map.pieceName(victim))."
                    }
                    return Response(text:text,path:path)
                }
            }
        }
        if let (move,after)=trials.first,let reply=after.moves.first(where:{$0.san.contains("+") || $0.san.contains("x")}),after.play(reply.uci) != nil {
            return Response(text:"Try \(move.san) for \(side). \(rival) can answer with \(reply.san), a \(reply.san.contains("+") ? "check" : "capture"). What would you play next?",path:[move.uci,reply.uci])
        }
        return nil
    }
}
