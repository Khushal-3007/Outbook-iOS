import SwiftUI

enum Quality:String,CaseIterable {
    case brilliant="Brilliant",great="Great",best="Best",excellent="Excellent",good="Good",book="Book",inaccuracy="Inaccuracy",mistake="Mistake",blunder="Blunder",miss="Miss",forced="Forced"
    var symbol:String {
        switch self {
        case .forced:return "arrow.right.circle"
        case .miss:return "scope"
        case .brilliant:return "diamond.fill"
        case .great:return "bolt.fill"
        case .best:return "star.fill"
        case .excellent:return "checkmark.seal.fill"
        case .good:return "checkmark.circle.fill"
        case .book:return "book.fill"
        case .inaccuracy:return "exclamationmark.triangle.fill"
        case .mistake:return "exclamationmark.circle.fill"
        case .blunder:return "xmark.octagon.fill"
        }
    }
    var tint:Color {
        switch self {
        case .brilliant,.great:return Color(red:0.02,green:0.38,blue:0.52)
        case .best,.excellent,.good:return Color(red:0.12,green:0.38,blue:0.21)
        case .book,.forced:return .ink
        case .inaccuracy,.mistake,.miss:return Color(red:0.62,green:0.29,blue:0.015)
        case .blunder:return Color(red:0.7,green:0.10,blue:0.14)
        }
    }
    static func band(_ loss:Double)->Quality {
        if loss <= 0.02 {return .excellent}
        if loss <= 0.05 {return .good}
        if loss <= 0.10 {return .inaccuracy}
        if loss <= 0.20 {return .mistake}
        return .blunder
    }
}
struct Reading {
    let white: Double
    let text:String
    init?(_ position:Position,_ lines:[Candidate],draw:Bool=false){
        if position.state=="Checkmate" {
            white=position.white ? 0:1
            text=position.white ? "0–1":"1–0"
        } else if position.terminal || draw {
            white=0.5;text="½–½"
        } else if let top=lines.first {
            text=top.score
            // Lichess WinPercent, https://lichess.org/page/accuracy
            let cp=top.cp ?? (top.score.hasPrefix("M-") ? -1000:1000)
            white=1/(1+exp(-0.00368208*Double(max(-1000,min(1000,cp)))))
        } else {return nil}
    }
}
struct Assessment {
    let quality:Quality
    let move:String
    let best:Candidate
    let reason:String
    var badge:some View {
        Label(quality.rawValue,systemImage:quality.symbol).font(.subheadline.bold())
            .foregroundStyle(quality.tint).lineLimit(1).minimumScaleFactor(0.72)
    }
    static func material(_ p:Position)->Int {
        let values:[Character:Int]=["p":1,"n":3,"b":3,"r":5,"q":9]
        return squares(p.fen).reduce(0){sum,c in sum+(values[Character(c.lowercased())] ?? 0)*(c.isUppercase ? 1 : -1)}
    }
    static func grade(_ before:Position,_ move:Ply,_ after:Position,_ prior:[Candidate],_ now:Reading,book:Bool)->Assessment? {
        guard let top=prior.first,let beforeScore=Reading(before,prior),let suggestion=top.san.first else{return nil}
        func make(_ q:Quality,_ reason:String)->Assessment {
            Assessment(quality:q,move:move.san,best:top,reason:reason)
        }
        let sign=before.white ? 1 : -1
        let loss=max(0,(beforeScore.white-now.white)*Double(sign))
        let exact=top.uci.first==move.uci
        if before.moves.count==1 && after.state != "Checkmate"{return make(.forced,"This was the only legal move.")}
        if after.state != "Checkmate" && book && (exact || loss<=0.05){return make(.book,"This move follows a line in the opening library.")}
        if after.state=="Checkmate"{return make(.best,"Checkmate. The king has no legal escape.")}
        if exact {
            let chance=before.white ? now.white:1-now.white
            if top.depth>=12 && chance>=0.45 && chance<0.94 && loss<=0.02,
               let reply=top.uci.dropFirst().first,reply.suffix(2)==move.uci.suffix(2),
               let taken=after.play(reply),let follow=top.uci.dropFirst(2).first,let next=taken.play(follow),
               (material(before)-material(next))*sign>=3 {
                return make(.brilliant,"Even after the engine’s reply takes material, your position holds. Preview the continuation to see the compensation.")
            }
            if prior.count>1,prior[1].depth>=12,top.depth==prior[1].depth,
               let second=Reading(before,[prior[1]]),chance>=0.42,loss<=0.03,
               (beforeScore.white-second.white)*Double(sign)>0.16 {
                return make(.great,"The next engine choice, "+(prior[1].san.first ?? "another move")+", gives up a substantial advantage compared with this move.")
            }
            return make(.best,"Stockfish ranked this move first at depth \(top.depth).")
        }
        let win=before.white ? beforeScore.white : 1-beforeScore.white
        if win>=0.75 && win-loss<=0.60 && win-loss>=0.40 {
            return make(.miss,"You had a winning chance. Compare "+suggestion+" with the move you played.")
        }
        let q=Quality.band(loss)
        let reason=loss<=0.05 ? "Close to the engine’s first choice, \(suggestion)." : "Try \(suggestion) instead. The estimated score for \(before.white ? "White":"Black") fell by \(Int((loss*100).rounded())) percentage points."
        return make(q,reason)
    }
}
struct ScoreRail:View {
    let reading:Reading?
    let flipped:Bool
    var body:some View {
        GeometryReader { g in
            ZStack(alignment:flipped ? .top:.bottom){
                Color(red:0.16,green:0.14,blue:0.15)
                Color.white.frame(height:g.size.height*CGFloat(reading?.white ?? 0.5))
            }.clipShape(Capsule()).overlay(Capsule().stroke(Color.ink.opacity(0.28)))
        }.frame(width:12).glide(reading?.white)
        .accessibilityElement(children:.ignore).accessibilityLabel("White evaluation "+(reading?.text ?? "unavailable"))
    }
}

struct DrillVerdict:View {
    let before:Position
    let played:Ply
    let after:Position
    let flipped:Bool
    @State private var reading:Reading?
    @State private var grade:Assessment?
    @State private var score:String?
    var body:some View {
        VStack(alignment:.leading,spacing:6){
            if let grade {
                HStack{grade.badge; Spacer();Text(score ?? "").monospacedDigit()}
                Text(grade.reason).font(.subheadline)
            } else if score==nil {ProgressView("Checking your move")}
            else {Text("Engine grade unavailable").font(.footnote)}
            HStack(spacing:8){
                ScoreRail(reading:reading,flipped:flipped)
                Diagram(fen:after.fen,flipped:flipped,last:played.uci)
            }.aspectRatio(1.06,contentMode:.fit)
        }.task {
            let prior=await Searcher.shared.run(root:before.fen,path:[],at:before,preset:0)
            guard !Task.isCancelled else{return}
            let next=await Searcher.shared.run(root:before.fen,path:[played.uci],at:after,preset:0)
            guard !Task.isCancelled else{return}
            score="—"
            if let value=Reading(after,next) {
                score=value.text;reading=value
                let name=openingName([Node(fen:before.fen),Node(fen:after.fen,ply:played)])
                grade=Assessment.grade(before,played,after,prior,value,book:name.hasPrefix("Exact") || name.hasPrefix("Position match"))
            }
        }
    }
}

func checkGrading()->Bool {
    guard let p=Position(fen:startFEN),let m=p.moves.first(where:{$0.san=="e4"}),let after=p.play(m.uci) else{return false}
    let best=Candidate(uci:["e2e4"],san:["e4"],score:"+0.00",depth:14,cp:0)
    let alt=Candidate(uci:["d2d4"],san:["d4"],score:"-3.00",depth:14,cp:-300)
    guard let even=Reading(after,[best]),let loss=Reading(after,[alt]) else{return false}
    let bands:[Quality]=[.excellent,.good,.inaccuracy,.mistake,.blunder]
    return even.white == 0.5 && loss.white<0.3 &&
        [0.01,0.03,0.07,0.15,0.25].map(Quality.band)==bands &&
        Assessment.grade(p,m,after,[best],even,book:true)?.quality == .book &&
        Assessment.grade(p,m,after,[best],even,book:false)?.quality == .best &&
        Assessment.grade(p,m,after,[best,alt],even,book:false)?.quality == .great
}
