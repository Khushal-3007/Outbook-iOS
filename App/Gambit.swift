import Foundation

/// The course lines are examples for learning a plan, not unique best moves.
enum GambitBranch: String, Codable, CaseIterable {
    case declined = "Declined"
    case accepted = "Accepted"
    case slav = "Slav"

    var move: String {
        switch self {
        case .declined: return "e6"
        case .accepted: return "dxc4"
        case .slav: return "c6"
        }
    }
    func plan(black: Bool) -> String {
        switch (self,black) {
        case (.declined,false): return "Attack d5 with a knight, bring out the c1 bishop and get ready to castle."
        case (.declined,true): return "Support d5, develop the kingside and castle. Look for a chance to challenge d4 with the c-pawn."
        case (.accepted,false): return "Develop while Black holds the pawn. Clear the f1 bishop’s path to c4 and recover it."
        case (.accepted,true): return "Use the time White spends recovering the pawn. Develop a knight and challenge d4 instead of clinging to c4."
        case (.slav,false): return "Support d4 with a knight. If Black takes on c4, check whether a4 can stop the b-pawn from defending it."
        case (.slav,true): return "Support d5 with the c-pawn and develop the knight. After taking on c4, look for a safe square for the c8 bishop."
        }
    }
}

enum Gambit {
    static let title = "Queen's Gambit"
    static let skills = ["Recall","Reason","Adapt","Transfer"]

    // Each entry contains a position, its teaching target, a first clue, and an explanation.
    // Reason cards also contain a plausible misconception for the learner to distinguish.
    private static let cards: [Drill] = {
        var cards = [Drill]()
        func add(_ branch:GambitBranch,_ skill:String,_ line:String,_ prompt:String,_ clue:String,_ explanation:String,_ distractor:String? = nil) {
            let choices = distractor.map { [explanation,$0,"I have a different plan."] } ?? []
            cards.append(Drill(course:title,skill:skill,prompt:prompt,line:line,feedback:explanation,
                               choices:choices,branch:branch,clue:clue))
        }
        // Recall follows the selected variation in order, including both players' replies.
        func recall(_ branch:GambitBranch,_ line:String,_ notes:[(String,String)]) {
            let moves = line.split(separator:" ")
            precondition(moves.count == notes.count)
            for (i,note) in notes.enumerated() {
                let prompt = i == 3 ? "How does Black enter the \(branch.rawValue) line?" : "What comes next in this line?"
                add(branch,"Recall",moves.prefix(i+1).joined(separator:" "),prompt,note.0,note.1)
            }
        }
        let stem = [
            ("Take central space with the pawn in front of your queen.","The pawn on d4 controls c5 and e5."),
            ("Meet White’s central pawn with your own queen’s pawn.","The pawn on d5 controls e4 and c4."),
            ("Use a flank pawn to challenge the pawn on d5.","White offers the c-pawn to draw Black’s d-pawn out of the center.")
        ]
        recall(.declined,"d4 d5 c4 e6 Nc3 Nf6 Bg5 Be7 e3 O-O",stem + [
            ("Defend d5 and free the bishop on f8.","The e-pawn protects d5. The bishop on c8 now needs another route."),
            ("Develop the queen’s knight toward d5.","The knight on c3 and pawn on c4 both attack d5."),
            ("Bring out the king’s knight to protect d5.","The knight guards d5 and e4 and clears g8 for castling."),
            ("Find the diagonal from c1 toward Black’s queen.","The bishop pins the knight on f6 to the queen. Moving the knight could cost Black the queen."),
            ("Put a piece between the pinned knight and the queen.","The bishop on e7 breaks the pin and clears f8 for castling."),
            ("Free your remaining bishop and support d4.","The e-pawn guards d4 and opens the f1 bishop’s path toward c4."),
            ("Move the king out of the center while the path is clear.","Castling tucks the king behind three pawns and brings the h8 rook to f8.")
        ])
        recall(.accepted,"d4 d5 c4 dxc4 Nf3 Nf6 e3 e6 Bxc4 c5 O-O a6",stem + [
            ("Which white pawn can your d-pawn capture?","Black takes the offered pawn and gives up the pawn’s control of e4."),
            ("Develop a knight that guards d4.","The knight on f3 supports d4 while White prepares to recover the pawn."),
            ("Keep White from building an easy center with e4.","The knight controls e4 and clears g8 for castling."),
            ("Clear the diagonal between f1 and c4.","The e-pawn frees the bishop to take back on c4."),
            ("Make room for the f8 bishop to support a future c5.","The e-pawn frees the bishop and guards d5. The bishop can protect c5 once it is clear."),
            ("Recover the pawn with a developing move.","The bishop takes on c4 and looks along the diagonal toward f7."),
            ("Attack d4 with a flank pawn.","The c-pawn challenges White’s center before White can consolidate."),
            ("Your kingside pieces have moved. Secure your king.","Castling gets the king off the e-file and activates the rook."),
            ("Support a two-square push of the b-pawn.","The a-pawn supports b5, where a pawn could attack the bishop on c4.")
        ])
        recall(.slav,"d4 d5 c4 c6 Nf3 Nf6 Nc3 dxc4 a4 Bf5 e3 e6",stem + [
            ("Support d5 without blocking your c8 bishop.","The c-pawn defends d5 while the diagonal from c8 stays open."),
            ("Develop the knight that can protect d4.","The knight supports d4 and controls e5."),
            ("Challenge White’s control of e4.","The knight on f6 controls e4 and reinforces d5."),
            ("Increase the pressure on d5 with a developing move.","The knight on c3 attacks d5 and helps prepare e4."),
            ("Can the d-pawn take the offered pawn now?","Black takes on c4. White must consider whether Black can hold the pawn with b5."),
            ("Make it harder for Black to support c4 with a pawn on b5.","The pawn on a4 controls b5 before White tries to take back on c4."),
            ("Develop the c8 bishop before pushing the e-pawn.","The bishop comes outside the future pawn chain and helps control e4."),
            ("Prepare to recover the pawn on c4.","The e-pawn clears a route from f1 to c4 for the bishop."),
            ("Now that the c8 bishop is active, free the other bishop.","The e-pawn opens the f8 bishop’s diagonal and controls d5.")
        ])

        add(.declined,"Reason","d4 d5 c4 e6 Nc3 Nf6 Bg5","Develop the c1 bishop to pressure the defender of d5.","Trace the diagonal toward Black’s queen.","It pins the f6 knight to the queen on d8.","It immediately checks the king on e8.")
        add(.declined,"Reason","d4 d5 c4 e6 Nc3 Nf6 Bg5 Be7","Break the pin without moving the knight.","Look for an empty square between f6 and d8.","The bishop shields the queen and clears f8 for castling.","The bishop attacks the knight on c3.")
        add(.accepted,"Reason","d4 d5 c4 dxc4 Nf3 Nf6 e3","Free the piece that can recover the gambit pawn.","Trace the diagonal from f1 to c4.","The e-pawn opens the f1 bishop’s diagonal to c4.","The e-pawn directly attacks c4.")
        add(.accepted,"Reason","d4 d5 c4 dxc4 Nf3 Nf6 e3 e6 Bxc4 c5","Use a flank pawn to contest White’s center.","Which white pawn on the fourth rank is beside the c-file?","The c-pawn attacks d4.","The c-pawn gives check.")
        add(.slav,"Reason","d4 d5 c4 c6 Nf3 Nf6 Nc3 dxc4 a4","Discourage Black’s b-pawn advance.","Find a pawn that can control b5 without moving a central pawn.","It challenges a pawn that tries to support c4 from b5.","It directly recaptures the pawn on c4.")
        add(.slav,"Reason","d4 d5 c4 c6 Nf3 Nf6 Nc3 dxc4 a4 Bf5","Develop the queen’s bishop where it controls e4.","Follow the open diagonal from c8.","The bishop controls e4 before the e-pawn closes its route.","The bishop now guards the pawn on c4.")

        add(.declined,"Adapt","d4 d5 c4 e6 Nc3 Nf6 cxd5 exd5 Bg5","Black recaptured with a pawn. How can you still pin the knight?","Look behind the knight on f6.","The g5 bishop pins the knight to the queen even after the pawn exchange.")
        add(.declined,"Adapt","d4 d5 c4 e6 Nc3 Nf6 cxd5 exd5","White exchanged early. Restore a pawn on d5.","Which recapture also frees your c8 bishop?","Recapturing with the e-pawn restores the d5 pawn and opens the c8 diagonal.")
        add(.accepted,"Adapt","d4 d5 c4 dxc4 Nf3 a6 e3","Black prepared a queenside pawn push. Open a route to c4.","Use the pawn that blocks the f1 bishop.","White prepares to take back with the bishop. Check for a possible b5 before recapturing.")
        add(.accepted,"Adapt","d4 d5 c4 dxc4 e4 e5","White built a broad center. Challenge d4 with the e-pawn.","A two-square pawn push can attack the base of the center.","Black puts pressure on d4 before White gets both knights out.")
        add(.slav,"Adapt","d4 d5 c4 c6 cxd5 cxd5 Nc3","Black recaptured on d5. Develop with a threat to that pawn.","Which knight can reach d5 in two moves from its starting square?","The knight on c3 attacks d5 and controls e4.")
        add(.slav,"Adapt","d4 d5 c4 c6 cxd5 cxd5","White exchanged on d5. Restore the center with a pawn.","Use the pawn that originally supported d5.","The c-pawn recaptures and leaves the c8 bishop’s diagonal open.")

        add(.declined,"Transfer","Nf3 d5 d4 e6 c4 Nf6 Nc3 Be7 Bf4","The usual pin is gone. Develop the queen’s bishop to attack c7.","Which bishop move lines up e5, d6 and c7?","From f4 the bishop attacks c7 and stays outside a future e3 pawn chain.")
        add(.declined,"Transfer","d4 d5 Nf3 Nf6 c4 e6 Nc3 Be7 Bf4 O-O","White developed differently. Finish king safety now.","The pieces between your king and h8 rook have moved.","Castling removes the king from the center before pawn exchanges open files.")
        add(.accepted,"Transfer","d4 d5 c4 dxc4 e3 Nf6 Bxc4","Your knight is still at home. Can you recover the pawn now?","Check the route that e3 cleared.","The bishop needs no help from a knight to capture the unprotected pawn on c4.")
        add(.accepted,"Transfer","d4 d5 c4 dxc4 e3 Nf6 Bxc4 e6 Nf3 c5","White used a different move order. Challenge d4 with a flank pawn.","The c-pawn can advance two squares.","Black attacks the center with c5 despite White recovering the pawn earlier.")
        add(.slav,"Transfer","d4 d5 c4 c6 Nf3 Nf6 e3 Bf5 Nc3","Black brought the bishop out early. Add a second attacker to d5.","Your c4 pawn is already attacking. Develop a knight to help.","The knight on c3 increases pressure on d5 and controls e4.")
        add(.slav,"Transfer","d4 d5 c4 c6 Nf3 Nf6 e3 Bf5","White played e3 instead of Nc3. Develop the c8 bishop to control e4.","Find a safe square on the c8 diagonal that also controls e4.","Black develops outside the pawn chain while the e-pawn is still on e7.")
        return cards
    }()
    static func deck(_ skill:String,branch:GambitBranch? = nil) -> [Drill] {
        cards.filter { $0.skill == skill && (branch == nil || $0.branch == branch) }
    }
}

func verifyGambit() -> Bool {
    var count = 0
    for branch in GambitBranch.allCases {
        for skill in Gambit.skills {
            let cards = Gambit.deck(skill,branch:branch)
            guard cards.contains(where:{$0.black}), cards.contains(where:{!$0.black}) else { return false }
            for card in cards {
                guard let p = card.position, p.white != card.black,
                      p.moves.contains(where:{$0.san == card.answer}),
                      p.play(card.answer) != nil,
                      card.clue?.isEmpty == false, !card.feedback.isEmpty else { return false }
                if skill == "Reason" && (Set(card.choices).count != 3 || !card.choices.contains(card.feedback)) { return false }
                count += 1
            }
        }
    }
    // A prior installed version encoded Drill without branch, rootFEN or clue.
    let old = #"{"course":"Queen's Gambit","skill":"Recall","prompt":"Next?","line":"d4 d5 c4","feedback":"Challenge d5.","choices":[]}"#
    guard let restored = try? JSONDecoder().decode(Drill.self,from:Data(old.utf8)),
          let current = Gambit.deck("Recall",branch:.declined).first(where:{$0.line == restored.line}),
          restored.reviewKey == current.reviewKey, let root = Position(fen:startFEN)?.play("d4") else { return false }
    let fromGame = Drill(course:"My games",skill:"Game review",prompt:"Reply",line:"d5",feedback:"",rootFEN:root.fen)
    let a = Drill(course:Gambit.title,skill:"Transfer",prompt:"",line:"Nf3 Nf6 Nc3 Nc6 d4",feedback:"")
    let b = Drill(course:Gambit.title,skill:"Transfer",prompt:"",line:"Nc3 Nc6 Nf3 Nf6 e4",feedback:"")
    let c = Drill(course:Gambit.title,skill:"Recall",prompt:"",line:b.line,feedback:"")
    return count == 52 && fromGame.black && fromGame.position?.play(fromGame.answer) != nil &&
        a.reviewKey == b.reviewKey && b.reviewKey != c.reviewKey
}
