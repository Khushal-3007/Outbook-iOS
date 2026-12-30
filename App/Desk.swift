import SwiftUI
struct Desk:View{
 @EnvironmentObject var lib:Library
 @Environment(\.accessibilityReduceMotion) var reduceMotion
 @State private var expanded=false
 let s:Study
 init(s:Study){self.s=s}
 @State private var activeSearch:UUID?
 @State private var liveKey=""
 @State private var preliminary:Candidate?
 @State private var lastRail:Reading?
 @State private var previousMark:Node?
 @State private var evaluations=[String:[Candidate]]()
 @State private var grades=[String:Assessment]()
 @State private var showAlternative=false
 @State private var reviewEnabled=false
 var enabled:Bool{s.originalPGN == nil || reviewEnabled}
 func cacheKey(_ n:Node)->String{"\(n.id)-\(preset)"}
 var grade:Assessment?{enabled ? grades[cacheKey(s.node)] : nil}
 @State private var token=""
 @State private var preview=[String]()
 @State private var edit=false
 @State private var label=""
 @State private var note=""
 @State private var comparison:Int?
 @State private var practice=false
 @State private var stopped=false
 @AppStorage("preset") var preset=0
 @Environment(\.scenePhase) var phase
 var id:String{"\(s.node.id)-\(preset)-\(stopped)-\(phase)-\(enabled)"}
 // The coach and grading only see final, validated MultiPV results.
 var results:[Candidate]{enabled ? evaluations[cacheKey(s.node)] ?? [] : []}
 var visibleLines:[Candidate]{
    if results.isEmpty,liveKey==cacheKey(s.node),let preliminary{return [preliminary]}
    return results
 }
 func rail(_ p:Position)->some View{
    let current=Reading(p,visibleLines,draw:s.repetitions>=5)
    // Keep the bar's prior geometry while waiting. Never label it as the new score.
    return ScoreRail(reading:current ?? lastRail,flipped:s.flipped)
        .opacity(current != nil ? 1 : (lastRail == nil ? 0 : 0.42))
        .accessibilityHidden(current == nil)
 }
 func remember(_ answer:[Candidate],for key:String){
    guard !answer.isEmpty else{return}
    if evaluations.count>=96,evaluations[key]==nil,
       let oldest=evaluations.keys.first(where:{$0 != cacheKey(s.node)}){
        evaluations[oldest]=nil;grades[oldest]=nil
    }
    evaluations[key]=answer
 }
 func change(_ body:(inout Study)->Void){var copy=s;body(&copy);lib.save(copy)}
 func go(_ i:Int){change{$0.jump(i)}}
 func command(_ c:String){
 switch c{
 case "back":go(s.node.parent ?? 0)
 case "return":change{$0.resume()}
 case "next":go(s.next ?? s.cursor)
 case "analysis":change{$0.panel=2}
 case "save":label=s.node.label;note=s.node.note;edit=true
 default:break
 }
 }
 var lesson:String{
 guard let j=s.canonical.firstIndex(of:s.cursor),let course=Course.all.first(where:{$0.title==s.title}) else{return s.node.note}
 return j==0 ? course.overview : course.notes.indices.contains(j-1) ? course.notes[j-1] : ""
 }
 var body:some View{
 NavigationStack{
 GeometryReader{geo in
 if let p=Position(fen:s.node.fen){
 workspace(p,geo)
 }
 }.scrollDismissesKeyboard(.interactively).background{Color.paper.ignoresSafeArea()}.toolbar(.hidden,for:.navigationBar)
 .overlay(alignment:.bottom){
 if let old=previousMark {
 HStack{Text("Position saved"); Spacer();Button("Undo"){
 change{study in
 if let i=study.nodes.firstIndex(where:{$0.id==old.id}){
 study.nodes[i].saved=old.saved;study.nodes[i].note=old.note;study.nodes[i].label=old.label
 }
 };previousMark=nil
 }.fontWeight(.bold)}.padding().background(Color.forest,in:Capsule()).foregroundStyle(.white).tint(.white).padding()
 .task(id:old.id){try? await Task.sleep(for:.seconds(5));if !Task.isCancelled{previousMark=nil}}
 }
 }.glide(previousMark?.id).navigationBarTitleDisplayMode(.inline)
 .alert("Save position",isPresented:$edit){
 TextField("Label",text:$label);TextField("Notes",text:$note)
 Button("Save"){previousMark=s.node;change{$0.nodes[s.cursor].saved=true;$0.nodes[s.cursor].label=label;$0.nodes[s.cursor].note=note}}
 Button("Cancel",role:.cancel){}
 }
 .sheet(isPresented:$showAlternative){
 if let i=s.node.parent,let line=grade?.best {
 var draft:Study {var d=s;d.jump(i);for move in line.uci.prefix(6){if !d.add(move){break}};return d}
 VStack(spacing:16){
 Text("Engine line").font(.system(.title,design:.serif))
 Diagram(fen:draft.node.fen,flipped:s.flipped)
 Text(line.san.prefix(6).joined(separator:"  ")).font(.headline)
 Button("Explore line"){lib.save(draft);showAlternative=false}.buttonStyle(PaperButton())
 Button("Close"){showAlternative=false}
 }.padding().background{Folio()}
 }
 }
 .sheet(isPresented:$practice){NavigationStack{TrainingView(course:s.title).toolbar{ToolbarItem(placement:.cancellationAction){Button("Done"){practice=false}}}}}
 .sheet(isPresented:Binding(get:{!preview.isEmpty},set:{if !$0{preview=[]}})){
 var draft:Study {var d=s;for m in preview{if !d.add(m){break}};return d}
 VStack{Text("Line preview").font(.system(.title2,design:.serif).bold());Diagram(fen:draft.node.fen,flipped:s.flipped);Text(draft.path.suffix(preview.count).compactMap{draft.nodes[$0].ply?.san}.joined(separator:" "))
 Button("Explore line"){lib.save(draft);preview=[]}.buttonStyle(PaperButton());Button("Close"){preview=[]}}.padding().frame(maxWidth:.infinity,maxHeight:.infinity).background{Folio()}
 }
 }
 }
 @ViewBuilder private func workspace(_ p:Position,_ geo:GeometryProxy)->some View{
 let boardSize=max(1,min(geo.size.width-(enabled ? 36:20),geo.size.height*(expanded ? 0.26:0.55)))
 VStack(spacing:0){
 masthead(p)
 HStack(spacing:6){
 if enabled { rail(p).frame(height:boardSize) }
 Group{
 if p.terminal || s.repetitions>=5 {Diagram(fen:p.fen,flipped:s.flipped,last:s.node.ply?.uci ?? "")}
 else {InteractiveBoard(position:p,flipped:s.flipped,last:s.node.ply?.uci ?? ""){m in change{_=$0.add(m)}}}
 }.frame(width:boardSize,height:boardSize).boardFinish()
 }.padding(.top,4)
 if !expanded {
 notation
 compactCoach(p)
 }else{
 VStack(spacing:0){
 workHeader
 ScrollViewReader{reader in
 ScrollView{
 VStack(alignment:.leading,spacing:6){
 Color.clear.frame(height:0).id("top")
 panel(p,reader)
 Text(openingName(s.path.map{s.nodes[$0]})).font(.footnote).foregroundStyle(Color.captionInk)
 }.padding(.horizontal,18).padding(.bottom,22).frame(maxWidth:.infinity,alignment:.leading)
 }.onChange(of:s.cursor){reader.scrollTo("top",anchor:.top)}.onChange(of:s.panel){reader.scrollTo("top",anchor:.top)}
 }.glide(s.panel)
 }.background(Color(red:1,green:0.985,blue:0.956),in:UnevenRoundedRectangle(topLeadingRadius:26,topTrailingRadius:26))
 .shadow(color:Color.ink.opacity(0.08),radius:14,y:-3)
 }
 playback
 }.glide(expanded)
 .task(id:id){await evaluate(p)}.onDisappear{activeSearch=nil}
 }
 @MainActor private func evaluate(_ p:Position) async {
    guard !Task.isCancelled else{return}
    let generation=UUID()
    activeSearch=generation
    guard phase == .active,!stopped,enabled else{return}
    let key=id
    let path=s.path.compactMap{s.nodes[$0].ply?.uci}
    let current=cacheKey(s.node)
    if liveKey != current {preliminary=nil;liveKey=current}
    var answer=evaluations[current] ?? []
    if answer.isEmpty && !p.terminal && s.repetitions<5 {
        token=""
        answer=await Searcher.shared.run(root:s.nodes[0].fen,path:path,at:p,preset:preset){ lead in
            guard activeSearch==generation,liveKey==current,token != key,
                  lead.depth >= (preliminary?.depth ?? 0) else{return}
            preliminary=lead
            lastRail=Reading(p,[lead])
        }
    }
    guard !Task.isCancelled,activeSearch==generation else{return}
    // Close the stream before fetching the parent. Queued callbacks cannot
    // overwrite this result even if the user returns to the same node.
    token=key;preliminary=nil
    remember(answer,for:current)
    guard let reading=Reading(p,answer,draw:s.repetitions>=5) else{return}
    lastRail=reading
    guard let parent=s.node.parent,let ply=s.node.ply,let before=Position(fen:s.nodes[parent].fen) else{return}
    let previous=cacheKey(s.nodes[parent])
    var prior=evaluations[previous] ?? []
    if prior.isEmpty {prior=await Searcher.shared.run(root:s.nodes[0].fen,path:Array(path.dropLast()),at:before,preset:preset)}
    guard !Task.isCancelled,activeSearch==generation else{return}
    remember(prior,for:previous)
    let opening=openingName(s.path.map{s.nodes[$0]})
    grades[current]=Assessment.grade(before,ply,p,prior,reading,book:opening.hasPrefix("Exact") || opening.hasPrefix("Position match"))
 }
 func moveLabel(_ index:Int)->String{
 let n=s.nodes[index]
 guard let k=n.parent,let m=n.ply else{return "Start"}
 let parts=s.nodes[k].fen.split(separator:" ")
 return String(parts[5])+(parts[1]=="w" ? ". ":"… ")+m.san
 }
 func prompt(_ p:Position)->String {
 if !enabled{return "Turn on analysis to review your moves."}
 if p.terminal || s.repetitions>=5{return statusText(p)}
 if let grade, [.mistake,.blunder,.miss,.inaccuracy].contains(grade.quality){return grade.reason}
 if let idea=Teaching.lesson(p,opening:s.title),let tip=Teaching.teaching(idea,on:p,compare:false){return tip.text}
 if !lesson.isEmpty{return lesson}
 if let grade,grade.quality != .book{return grade.reason}
 if let san=s.node.ply?.san{return "What changed after "+san+"?"}
 return "Play a move on the board or ask the coach for a hint."
 }
 func compactCoach(_ p:Position)->some View{
 VStack(alignment:.leading,spacing:0){
 HStack{
 Button{
 if !enabled{reviewEnabled=true}
 change{$0.panel=0};expanded=true
 }label:{
 HStack(spacing:6){Text(enabled ? "Coach":"Analyze").font(.headline);Image(systemName:"chevron.up").font(.caption.bold())}.frame(minHeight:44)
 }
 Spacer()
 if let grade{grade.badge}
 }.foregroundStyle(Color.ink)
 ScrollView{
 Text(prompt(p)).font(.system(.title3,design:.serif)).lineSpacing(3).frame(maxWidth:.infinity,alignment:.leading).padding(.bottom,8)
 }.id(s.node.id).scrollBounceBehavior(.basedOnSize)
 }.padding(.horizontal,22).frame(maxWidth:.infinity,maxHeight:.infinity,alignment:.topLeading)
 }
 func masthead(_ p:Position)->some View{
 HStack(spacing:6){
 Button{lib.active=nil}label:{Image(systemName:"chevron.left").frame(width:44,height:48)}.accessibilityLabel("Done")
 VStack(alignment:.leading,spacing:2){
 Text(s.title).font(.system(.title2,design:.serif).weight(.semibold)).lineLimit(1).minimumScaleFactor(0.7)
 HStack(spacing:8){
 Circle().fill(p.white ? Color.white:Color.ink).overlay(Circle().stroke(Color.ink)).frame(width:10,height:10)
 Text(statusText(p)).lineLimit(1)
 if enabled{Text(Reading(p,visibleLines,draw:s.repetitions>=5)?.text ?? "—").monospacedDigit()}
 }.font(.subheadline.weight(.medium)).foregroundStyle(Color.captionInk)
 }.padding(.vertical,6)
 Spacer(minLength:0)
 if s.checkpoint != nil{Button("Return"){command("return")}}else{
 Button{command("save")}label:{Image(systemName:s.node.saved ? "bookmark.fill":"bookmark").frame(width:40,height:44)}.accessibilityLabel("Bookmark")}
 Menu{
 Button("Flip board",systemImage:"arrow.triangle.2.circlepath"){change{$0.flipped.toggle()}}
 ForEach(0..<4){i in
 Button(["Coach","Move list","Analysis","Branches"][i]){change{$0.panel=i};expanded=true}
 }
 Divider()
 Menu("Legal moves"){
 if let p=Position(fen:s.node.fen){
 ForEach(p.moves,id:\.self){m in Button(m.san){change{_=$0.add(m.uci)}}}
 }
 }.disabled(s.repetitions>=5)

 Button("Go to start",systemImage:"backward.end.fill"){go(0)}.disabled(s.cursor==0)
 Button("Go to end",systemImage:"forward.end.fill"){var d=s;while let i=d.next{d.jump(i)};lib.save(d)}.disabled(s.next==nil)
 Divider()
 ShareLink("Share PGN",item:s.pgn)
 Button("Copy FEN"){UIPasteboard.general.string=s.node.fen}
 Button("Add to White repertoire"){change{$0.nodes[s.cursor].side="White"}}
 Button("Add to Black repertoire"){change{$0.nodes[s.cursor].side="Black"}}
 if !s.node.side.isEmpty{Button("Remove from repertoire"){change{$0.nodes[s.cursor].side=""}}}
 }label:{Image(systemName:"ellipsis").frame(width:44,height:44)}.accessibilityLabel("Study options")
 }.foregroundStyle(Color.ink).padding(.trailing,4)
 }
 var route:[Int]{s.checkpoint==nil && !s.canonical.isEmpty ? s.canonical:s.path}
 var notation:some View{
 let start=max(0,min((route.firstIndex(of:s.cursor) ?? 0)-2,route.count-5))
 return HStack(spacing:0){
 Menu{
 ForEach(route,id:\.self){i in Button(moveLabel(i)){go(i)}}
 }label:{Image(systemName:"list.number").frame(width:44,height:44)}.accessibilityLabel("Jump to move")
 ForEach(Array(route.dropFirst(start).prefix(5)),id:\.self){i in
 Button{go(i)}label:{
 Text(moveLabel(i).replacingOccurrences(of:" ",with:"")).font(.system(.subheadline,design:.rounded).weight(.semibold)).lineLimit(1).minimumScaleFactor(0.6)
 .frame(maxWidth:.infinity,minHeight:32).foregroundStyle(Color.ink)
 .background(i==s.cursor ? Color.white:Color.clear,in:Capsule())
 .frame(minHeight:44).contentShape(Rectangle())
 }.accessibilityAddTraits(i==s.cursor ? .isSelected:[])
 }
 if route.count==1{Spacer()}
 }.padding(.trailing,6).padding(.horizontal,10).padding(.vertical,4).overlay(alignment:.bottom){Divider().padding(.horizontal,22)}
 }
 func statusText(_ p:Position)->String{
 if s.repetitions>=5{return "Fivefold repetition"}
 if !p.state.isEmpty{return p.state}
 if s.repetitions>=3 || (Int(p.fen.components(separatedBy:" ")[4]) ?? 0)>=100{return "Draw claim available"}
 return p.white ? "White to move":"Black to move"
 }
 var workHeader:some View{
 HStack(spacing:8){
 Menu{
 ForEach(0..<4){i in
 Button{change{$0.panel=i}}label:{Label(["Coach","Moves","Analysis","Branches"][i],systemImage:["bubble.left","list.number","chart.bar","arrow.triangle.branch"][i])}
 }
 }label:{
 HStack(spacing:6){Text(["Coach","Moves","Analysis","Branches"][min(3,max(0,s.panel))]).font(.system(.title2,design:.serif));Image(systemName:"chevron.down").font(.caption.bold())}.frame(minHeight:46)
 }
 Spacer(minLength:0)
 if let grade{grade.badge}
 Button{expanded.toggle()}label:{Image(systemName:expanded ? "arrow.down.right.and.arrow.up.left":"arrow.up.left.and.arrow.down.right").frame(width:44,height:46)}.accessibilityLabel(expanded ? "Enlarge board":"Expand panel")
 }.padding(.leading,18).padding(.trailing,4).foregroundStyle(Color.ink)
 }
 var playback:some View{
 HStack(spacing:12){
 Button{command("back")}label:{Image(systemName:"chevron.left").frame(width:48,height:48).background(Color.ink.opacity(0.06),in:Circle())}.disabled(s.cursor==0).accessibilityLabel("Previous move")
 Group{
 if let next=s.next{
 Button{command("next")}label:{Text("Play "+(s.nodes[next].ply?.san ?? "")).lineLimit(1).frame(maxWidth:.infinity)}
 }else if s.cursor==s.canonical.last && Course.all.contains(where:{$0.title==s.title}){
 Button("Practice"){practice=true}
 }else if s.node.parent != nil{
 Button("Analysis"){reviewEnabled=true;change{$0.panel=2};expanded=true}
 }else{Button("Ask coach"){reviewEnabled=true;change{$0.panel=0};expanded=true}}
 }.buttonStyle(PaperButton()).frame(maxWidth:.infinity)
 Button{change{$0.flipped.toggle()}}label:{Image(systemName:"arrow.triangle.2.circlepath").frame(width:48,height:48).background(Color.ink.opacity(0.06),in:Circle())}.accessibilityLabel("Flip board")
 }.padding(.horizontal,18).padding(.vertical,8)
 }
 @ViewBuilder func panel(_ p:Position,_ reader:ScrollViewProxy)->some View{
 switch s.panel{
 case 0:
 if !enabled {
 Button("Start coach review"){reviewEnabled=true}.buttonStyle(PaperButton()).padding(.vertical,10)
 Text("Review moves at your own pace. Turn on the coach to see grades and the evaluation bar.").font(.subheadline)
 }else{
 if let grade,let parent=s.node.parent{
 VStack(alignment:.leading,spacing:6){
 Text(grade.reason).font(.system(.body,design:.serif)).lineSpacing(2)
 HStack{
 Button("Engine line"){showAlternative=true}.frame(minHeight:44)
 Spacer()
 Button("Retry",systemImage:"arrow.uturn.backward"){go(parent)}.buttonStyle(.bordered)
 }
 Divider()
 }
 }
 CoachView(position:p,previous:s.node.parent.flatMap{Position(fen:s.nodes[$0].fen)},last:s.node.ply,note:lesson,lines:results,context:s.node.id.uuidString,opening:s.title,preview:{preview=$0},command:command,scrollTo:{reader.scrollTo($0,anchor:.top)})
 }
 case 2:
 if !enabled {Button("Evaluate position"){reviewEnabled=true}.buttonStyle(PaperButton())}
 Text("Outbook estimates · Grades use Lichess win chances and published Chess.com loss bands. Special moves are estimates. Depth affects results.").font(.footnote).foregroundStyle(Color.captionInk)
 Picker("Search",selection:$preset){Text("Quick").tag(0);Text("Balanced").tag(1);Text("Deep").tag(2)}
 if enabled && (stopped || token != id) {Button{stopped.toggle()}label:{HStack{if !stopped{ProgressView().controlSize(.small)};Text(stopped ? "Resume analysis":"Stop search")}.frame(minHeight:34)}.buttonStyle(.bordered).glide(stopped)}
 Text("Stockfish · Positive scores favor White. Tap a line to preview it.").font(.footnote).foregroundStyle(Color.captionInk)
 if results.isEmpty && !stopped && token==id{Text("No verified line")}
 let displayed=visibleLines
 if results.isEmpty,let lead=displayed.first{
 Text((stopped ? "Paused" : "Live") + " \u{00B7} Depth \(lead.depth)").font(.footnote.weight(.medium)).foregroundStyle(Color.captionInk)
 }
 ForEach(displayed.indices,id:\.self){i in
 let c=displayed[i]
 Button("\(c.score)  ·  Depth \(c.depth)   "+c.san.joined(separator:" ")){preview=c.uci}.multilineTextAlignment(.leading)
 }
 default:
 if s.panel==3 && s.nodes.count==1{Text("Play a move, go back, then try another reply to create a variation.").foregroundStyle(Color.captionInk)}
 if let i=comparison{HStack{Diagram(fen:s.node.fen,flipped:s.flipped);Diagram(fen:s.nodes[i].fen,flipped:s.flipped)};Button("Close comparison"){comparison=nil}}
 LazyVStack(alignment:.leading){
 ForEach(s.panel==1 ? s.path:Array(s.nodes.indices),id:\.self){i in
 let n=s.nodes[i]
 HStack{
 Button{go(i)}label:{
 VStack(alignment:.leading,spacing:3){
 Text(moveLabel(i)+"  "+n.label).bold()
 if s.panel==3,let parent=n.parent{Text("After "+moveLabel(parent)).font(.caption).foregroundStyle(Color.captionInk)}
 }.frame(maxWidth:.infinity,minHeight:44,alignment:.leading).contentShape(Rectangle())
 }
 Spacer()
 if enabled,let g=grades[cacheKey(n)]{g.badge}
 if i==s.cursor{Image(systemName:"checkmark.circle.fill").accessibilityLabel("Current position")}
 if s.panel==3 && i != s.cursor{Button("Compare"){comparison=i}.frame(minHeight:44)}
 }.frame(minHeight:44)
 if !n.note.isEmpty{Text(n.note).font(.footnote)}
 Divider()
 }
 }
 }
 }
}

