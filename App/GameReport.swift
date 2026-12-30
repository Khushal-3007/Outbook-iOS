import SwiftUI
import Charts

struct GameAnalysisHub:View {
    @EnvironmentObject var library:Library
    @State private var importing=false
    @State private var picked:UUID?
    @State private var failure=""
    var games:[Study] {library.all.compactMap{ item in
        var game=item
        if game.canonical.isEmpty{
            var route=[0]
            while let i=route.last,let next=game.nodes[i].preferred ?? game.nodes[i].children.first,next>i,game.nodes.indices.contains(next){route.append(next)}
            game.canonical=route
        }
        return game.canonical.count>1 ? game:nil
    }}
    var body:some View {
        Chapter {
            Section {
                Text("Find the turning point").font(.system(.largeTitle,design:.serif))
                Text("Review a completed game on this iPhone. Try a stronger move, then save the position for practice.")
                Button("Import completed PGN"){importing=true}.buttonStyle(PaperButton())
                if !failure.isEmpty {Text(failure).foregroundStyle(.red)}
            }
            Section("Saved games"){
                if games.isEmpty {Text("Games imported in Lab will also appear here.").foregroundStyle(Color.captionInk)}
                ForEach(games){ game in
                    Button {picked=game.id} label:{
                        HStack {
                            VStack(alignment:.leading){
                                Text(game.title).font(.system(.headline,design:.serif))
                                Text("\(game.canonical.count-1) half-moves · \(game.result)").font(.subheadline)
                            }
                            Spacer()
                            Image(systemName:"arrow.up.right")
                        }
                    }
                }
            }
        }.folio().navigationTitle("Analyze game")
        .sheet(isPresented:$importing){
            NavigationStack {
                ImportView(existingAction:{id in importing=false;picked=id}) { game in
                    library.save(game,show:false)
                    importing=false
                    if library.all.contains(where:{$0.id==game.id}) {picked=game.id}
                    else {failure="The game could not be saved. Check the storage on this iPhone."}
                }.toolbar{ToolbarItem(placement:.cancellationAction){Button("Cancel"){importing=false}}}
            }
        }
        .navigationDestination(item:$picked){id in
            if let game=games.first(where:{$0.id==id}){ GameReport(game:game) }
        }
    }
}

struct GameMoment:Identifiable {
    let id:Int
    let before:Position
    let after:Position
    let played:Ply
    let reading:Reading
    let grade:Assessment
    let loss:Double
    let book:Bool
    var label:String {
        let number=before.fen.split(separator:" ").last.map(String.init) ?? ""
        return number+(before.white ? ". ":"… ")+played.san
    }
    var important:Bool {loss>0.05 && grade.best.uci.first != played.uci}
    var drill:Drill? {
        guard let move=grade.best.san.first,before.play(move) != nil else{return nil}
        return Drill(course:"My games",skill:"Game review",prompt:"Find the engine’s preferred move for \(before.white ? "White":"Black").",line:move,feedback:"You played \(played.san). Compare \(move) and the reply \(grade.best.san.dropFirst().first ?? "at the end of the line").",rootFEN:before.fen)
    }
}

private struct GameReport:View {
    let game:Study
    @State private var moments=[GameMoment]()
    @State private var working=false
    @State private var problem=""
    @State private var job:Task<Void,Never>?
    @State private var selected:GameMoment?
    @State private var filter=0
    @State private var runID=UUID()
    var count:Int{game.canonical.count-1}
    @State private var sideOverride:Bool?
    var mine:Bool{sideOverride ?? (game.playerSide != "Black")}
    func accuracy(_ white:Bool)->String {
        let moves=moments.filter{$0.before.white==white && $0.grade.quality != .forced}
        guard !moves.isEmpty else{return "—"}
        let sum=moves.reduce(0.0){ total,m in
            total + max(0.0,103.1668*exp(-4.354*m.loss)-3.1668)
        }
        return String(format:"%.1f",sum/Double(moves.count))
    }
    var keyMoves:[GameMoment]{moments.filter{$0.before.white==mine && $0.important}.sorted{$0.loss>$1.loss}}
    var listed:[GameMoment]{filter==0 ? keyMoves:moments}
    var body:some View {
        ScrollView{
            LazyVStack(alignment:.leading,spacing:16){
                Text(game.title).font(.system(.title,design:.serif))
                Text("\(game.result) · You played \(mine ? "White":"Black")").foregroundStyle(Color.captionInk)
                Picker("Review side",selection:Binding(get:{mine},set:{sideOverride=$0})){
                    Text("White").tag(true)
                    Text("Black").tag(false)
                }.pickerStyle(.segmented)
                if working || !moments.isEmpty {
                    ProgressView(value:Double(moments.count),total:Double(max(count,1)))
                    Text("\(moments.count) of \(count) half-moves checked").monospacedDigit()
                }
                if !problem.isEmpty {Text(problem).foregroundStyle(.red)}
                if working {
                    Button("Stop analysis"){cancel()}.buttonStyle(.bordered)
                }else if moments.count<count{
                    Button(moments.isEmpty ? "Analyze game":"Continue analysis"){start()}.buttonStyle(PaperButton())
                }
                if moments.isEmpty{
                    Text("Stockfish checks the main line locally. Grades are estimates. Keep this screen open during analysis.")
                } else {
                    graph
                    HStack{Text("Estimated accuracy");Spacer();Text("♔ "+accuracy(true));Text("♚ "+accuracy(false))}.font(.headline)
                    if let first=keyMoves.first{
                        Button("Review turning point · "+first.label){selected=first}.buttonStyle(PaperButton())
                    }
                    totals
                    if let first=moments.first(where:{!$0.book}){
                        Button("First position outside the catalog · "+first.label){selected=first}
                        Text("Leaving the catalog is not a mistake.").font(.footnote).foregroundStyle(Color.captionInk)
                    }
                    Picker("Moves",selection:$filter){
                        Text("My key moves").tag(0)
                        Text("All moves").tag(1)
                    }.pickerStyle(.segmented)
                    if listed.isEmpty{Text("No major losses found for your side so far. See All moves to review either player.")}
                    ForEach(listed){entry in
                        Button {selected=entry}label:{
                            HStack{
                                Text(entry.label).font(.headline)
                                entry.grade.badge
                                Spacer()
                                Text(entry.reading.text).monospacedDigit()
                                Image(systemName:"chevron.right")
                            }.frame(minHeight:44)
                        }
                        Divider()
                    }
                }
            }.padding(20)
        }.folio().navigationTitle("Game review").navigationBarTitleDisplayMode(.inline)
        .onDisappear{cancel()}
        .sheet(item:$selected){entry in MomentReview(moment:entry,game:game)}
    }
    var graph:some View{
        VStack(alignment:.leading){
            Text("White’s chances").font(.system(.title2,design:.serif))
            Chart{
                RuleMark(y:.value("Equal",50)).foregroundStyle(Color.ink.opacity(0.3))
                ForEach(moments){point in
                    LineMark(x:.value("Half-move",point.id),y:.value("White",point.reading.white*100)).foregroundStyle(Color.sage)
                }
            }.chartYScale(domain:0...100).frame(height:122)
            .chartOverlay{proxy in
                GeometryReader{geo in
                    Rectangle().fill(.clear).contentShape(Rectangle()).onTapGesture{location in
                        if let plot=proxy.plotFrame,let x:Double=proxy.value(atX:location.x-geo[plot].minX){
                            selected=moments.min{abs(Double($0.id)-x)<abs(Double($1.id)-x)}
                        }
                    }
                }
            }
            Text("Tap the graph to inspect a move.").font(.footnote)
        }
    }
    var totals:some View{
        VStack(spacing:10){
            HStack{Text("Move types");Spacer();Text("White").frame(width:60);Text("Black").frame(width:60)}.font(.headline)
            ForEach(Quality.allCases,id:\.rawValue){q in
                let items=moments.filter{$0.grade.quality==q}
                if !items.isEmpty{
                    HStack{
                        Label(q.rawValue,systemImage:q.symbol).foregroundStyle(q.tint)
                        Spacer()
                        Text("\(items.filter{$0.before.white}.count)").frame(width:60)
                        Text("\(items.filter{!$0.before.white}.count)").frame(width:60)
                    }
                }
            }
        }.padding(14).background(Color.sage.opacity(0.06),in:RoundedRectangle(cornerRadius:18))
    }
    func cancel(){job?.cancel();job=nil;runID=UUID();working=false}
    func start(){
        cancel()
        problem="";working=true
        let ticket=runID
        job=Task{@MainActor in
            defer{if runID==ticket{working=false}}
            let route=game.canonical.map{game.nodes[$0]}
            var path=route.prefix(moments.count+1).compactMap{$0.ply?.uci}
            guard let initial=Position(fen:route[moments.count].fen) else{problem="Cannot open this game position.";return}
            var prior=await Searcher.shared.run(root:route[0].fen,path:path,at:initial,preset:0)
            for i in (moments.count+1)..<route.count {
                guard !Task.isCancelled,runID==ticket else{return}
                guard let before=Position(fen:route[i-1].fen),let ply=route[i].ply,let after=before.play(ply.uci),after.fen==route[i].fen else{problem="Cannot replay half-move \(i). Check the PGN.";return}
                path.append(ply.uci)
                let lines=await Searcher.shared.run(root:route[0].fen,path:path,at:after,preset:0)
                guard !Task.isCancelled,runID==ticket else{return}
                let name=openingName([route[i]])
                let book=name.hasPrefix("Exact") || name.hasPrefix("Position match")
                guard let previous=Reading(before,prior),let current=Reading(after,lines),
                      let mark=Assessment.grade(before,ply,after,prior,current,book:book) else{
                    problem="No verified score for half-move \(i). Let the phone cool down or retry.";return
                }
                let loss=max(0,(previous.white-current.white)*(before.white ? 1 : -1))
                moments.append(GameMoment(id:i,before:before,after:after,played:ply,reading:current,grade:mark,loss:loss,book:book))
                prior=lines
            }
        }
    }
}

private struct MomentReview:View {
    @Environment(\.dismiss) private var dismiss
    @EnvironmentObject var log:TrainingLog
    let moment:GameMoment
    let game:Study
    @State private var retry=false
    @State private var feedback=""
    @State private var step=0
    @State private var saved=false
    @State private var deep:Candidate?
    @State private var thinking=false
    @State private var message=""
    @State private var chosen:String?
    var best:Candidate{deep ?? moment.grade.best}
    var board:Position{
        if let chosen,let p=moment.before.play(chosen){return p}
        var p=moment.before
        for token in best.uci.prefix(step){guard let next=p.play(token) else{break};p=next}
        return p
    }
    var body:some View{
        NavigationStack{
            ScrollView{
                VStack(alignment:.leading,spacing:14){
                    HStack{
                        Text(moment.label).font(.system(.title,design:.serif))
                        Spacer()
                        moment.grade.badge
                    }
                    if retry{
                        Text(moment.before.white ? "Play a better move for White":"Play a better move for Black")
                        InteractiveBoard(position:moment.before,flipped:!moment.before.white){token in
                            feedback=token==best.uci.first ? "You found the engine’s first choice." : "That is legal. Compare it with the engine line."
                            chosen=token;retry=false
                        }.boardFinish()
                        Button("Show answer"){retry=false}
                    }else{
                        Diagram(fen:board.fen,flipped:!moment.before.white,last:chosen ?? (step>0 ? best.uci[step-1]:"")).boardFinish()
                        if !feedback.isEmpty{Text(feedback).fontWeight(.medium)}
                        Text(moment.grade.reason)
                        HStack {
                            Button("Retry"){chosen=nil;step=0;feedback="";retry=true}.buttonStyle(PaperButton())
                            Button("Game move"){chosen=moment.played.uci;step=0;feedback=""}.buttonStyle(.bordered)
                        }
                        Divider()
                        Text("Engine line · depth \(best.depth)").font(.system(.title3,design:.serif))
                        Text(best.san.prefix(8).joined(separator:"  ")).lineSpacing(4)
                        HStack{
                            Button("Back"){step=max(0,step-1);chosen=nil}.disabled(step==0 && chosen==nil)
                            Spacer()
                            Text("\(step) / \(min(8,best.uci.count))").monospacedDigit()
                            Spacer()
                            Button("Next move"){chosen=nil;step+=1}.disabled(step>=min(8,best.uci.count))
                        }.frame(minHeight:44)
                        Button{thinking=true;message=""} label:{
                            if thinking{ProgressView("Analyzing")}else{Text("Analyze deeper")}
                        }.disabled(thinking).frame(minHeight:44)
                        if !message.isEmpty{Text(message)}
                        if let drill=moment.drill, moment.important {
                            Button(saved ? "Added to reviews":"Practice this position later"){
                                saved=log.scheduleReview(drill)
                            }.buttonStyle(PaperButton()).disabled(saved)
                            if let error=log.error{Text(error).foregroundStyle(.red)}
                        }
                    }
                }.padding(20)
            }.folio().navigationTitle("Review move").navigationBarTitleDisplayMode(.inline)
            .toolbar{Button("Done"){dismiss()}}
            .task(id:thinking){
                guard thinking else{return}
                let path=game.canonical.prefix(moment.id).compactMap{game.nodes[$0].ply?.uci}
                let result=await Searcher.shared.run(root:game.nodes[0].fen,path:path,at:moment.before,preset:2)
                guard !Task.isCancelled else{return}
                if let new=result.first{
                    step=0;chosen=nil;deep=new
                    if new.uci.first != moment.grade.best.uci.first {message="The deeper search prefers a different move. The report uses the original pass."}
                }else{message="No deeper line available. Try again later."}
                thinking=false
            }
        }
    }
}
