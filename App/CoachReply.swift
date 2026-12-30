import SwiftUI
import OpenUILang

// The offline coach supplies strings as data. OpenUI never executes a user prompt.
enum ReplyDocument {
    static let schema = try? OpenUILang.Library(json: ##"{"root":"Reply","components":{"Reply":{"signature":"Reply(summary: string, evidence: string, action: string)","description":"Local chess explanation"}},"schema":{"type":"object","properties":{"Reply":{"$ref":"#/$defs/Reply"}},"$defs":{"Reply":{"type":"object","properties":{"summary":{"type":"string"},"evidence":{"type":"string"},"action":{"type":"string"}},"required":["summary","evidence","action"],"additionalProperties":false}}}}"##)
    struct Card {
        let summary:String
        let evidence:String
        let action:String
    }
    static func parse(_ answer:String, hasMoves:Bool)->Card? {
        guard let schema else {return nil}
        let parts=answer.components(separatedBy:"\nStockfish · ")
        let fields=[parts[0],parts.count>1 ? "Stockfish · "+parts.dropFirst().joined(separator:"\nStockfish · ") : "",hasMoves ? "Preview line" : "Ask another question"]
        let args=fields.compactMap { try? JSONEncoder().encode($0) }.map {String(decoding:$0,as:UTF8.self)}
        let result=schema.parse(LangText("root = Reply("+args.joined(separator:",")+")"))
        guard let root=result.root,root.typeName=="Reply",result.meta.errors.isEmpty else{return nil}
        let strings=["summary","evidence","action"].compactMap{key -> String? in
            guard let value=root.props[key],case .string(let content)=value.kind else{return nil}
            return content.string
        }
        guard strings==fields else{return nil}
        return Card(summary:strings[0],evidence:strings[1],action:strings[2])
    }
}
struct CoachReply:View {
    let answer:String
    let moves:[String]
    let position:Position
    let preview:([String])->Void
    let ask:()->Void
    @State private var expanded=false
    private var notation:[String] {
        var board=position
        var names=[String]()
        for token in moves {
            guard let ply=board.moves.first(where:{$0.uci==token || $0.san==token}),let next=board.play(token) else {return []}
            names.append(ply.san)
            board=next
        }
        return names
    }
    var body:some View {
        let card=ReplyDocument.parse(answer,hasMoves:!moves.isEmpty)
        VStack(alignment:.leading,spacing:10){
            Text(card?.summary ?? answer).textSelection(.enabled).lineSpacing(3)
            if let card,!card.evidence.isEmpty {
                DisclosureGroup("Engine details",isExpanded:$expanded){
                    Text(card.evidence).font(.subheadline).textSelection(.enabled)
                }
            }
            if !moves.isEmpty {
                if !notation.isEmpty {
                    LazyVGrid(columns:[GridItem(.adaptive(minimum:74))],alignment:.leading){
                        ForEach(Array(notation.enumerated()),id:\.offset){i,san in
                            Button(san){preview(Array(moves.prefix(i+1)))}
                                .frame(minHeight:44).accessibilityLabel("Preview through \(san), step \(i+1)")
                        }
                    }
                }
                Button(card?.action ?? "Preview line"){preview(moves)}.buttonStyle(PaperButton())
            } else {
                Button(card?.action ?? "Ask another question",action:ask).frame(minHeight:44)
            }
        }.padding(14).background(Color.paper,in:RoundedRectangle(cornerRadius:16))
            .overlay(RoundedRectangle(cornerRadius:16).stroke(Color.ink.opacity(0.2)))
    }
}
