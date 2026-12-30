import SwiftUI
struct Desk:View{
 @EnvironmentObject var lib:Library
 @Environment(\.accessibilityReduceMotion) var reduceMotion
 @Namespace private var underline
 let s:Study
 init(s:Study){self.s=s}
 @State private var lines=[Candidate]()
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
 var results:[Candidate]{token==id ? lines:[]}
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
 let boardSize=max(1,min(geo.size.width-44,geo.size.height*0.485))
 let reading=Reading(p,results,draw:s.repetitions>=5)
 VStack(spacing:0){
 HStack(spacing:8){
 if enabled{
 Text(reading?.text ?? "—").font(.subheadline.bold().monospacedDigit()).foregroundStyle(Color.ink)
 .padding(.horizontal,8).frame(height:28).background(.white,in:Capsule())
 }else{Button("Evaluate"){reviewEnabled=true}.font(.subheadline.bold())}
 Text(p.terminal ? p.state : (p.white ? "White to move":"Black to move")).font(.subheadline.weight(.medium))
 Spacer(minLength:1)
 if let grade{grade.badge}
 else if token != id && enabled && !stopped && !p.terminal && s.repetitions<5{ProgressView().controlSize(.small)}
 Button{change{$0.flipped.toggle()}}label:{Image(systemName:"arrow.triangle.2.circlepath").frame(width:44,height:44)}.accessibilityLabel("Flip board")
 }.lineLimit(1).minimumScaleFactor(0.7).padding(.leading,12).padding(.trailing,4)
 if s.repetitions>=5 {Text("Draw by fivefold repetition")}
 else if s.repetitions>=3 || (Int(p.fen.components(separatedBy:" ")[4]) ?? 0)>=100 {Text("Draw claim available")}
 HStack(spacing:8){
 if enabled{ScoreRail(reading:reading,flipped:s.flipped).frame(height:boardSize)}
 Group{
 if p.terminal || s.repetitions>=5 {Diagram(fen:p.fen,flipped:s.flipped)}
 else {InteractiveBoard(position:p,flipped:s.flipped,last:s.node.ply?.uci ?? ""){m in change{_=$0.add(m)}}}
 }.frame(width:boardSize,height:boardSize).boardFinish()
 }
 moveStrip
 panelTabs
 if s.checkpoint != nil {
 Button{command("return")}label:{Label("Return to lesson",systemImage:"arrow.uturn.backward").font(.subheadline.bold()).frame(maxWidth:.infinity,minHeight:44).background(Color.sage.opacity(0.12),in:Capsule())}.padding(.horizontal)
 }
 ScrollViewReader{reader in
 ScrollView{
 VStack(alignment:.leading,spacing:3){
 Color.clear.frame(height:0).id("top")
 panel(p,reader)
 Text(openingName(s.path.map{s.nodes[$0]})).font(.footnote).foregroundStyle(Color.captionInk)
 }.padding(.horizontal,14).padding(.bottom,22).frame(maxWidth:.infinity,alignment:.leading)
 }.onChange(of:s.cursor){reader.scrollTo("top",anchor:.top)}.onChange(of:s.panel){reader.scrollTo("top",anchor:.top)}
 }.background(Color.paper,in:RoundedRectangle(cornerRadius:18)).padding(.horizontal,10).glide(s.panel)
 Divider().padding(.horizontal,20)
 controls(p)


 }
 .task(id:id){
 guard phase == .active,!stopped,enabled else{return}
 let key=id
 let path=s.path.compactMap{s.nodes[$0].ply?.uci}
 let current=cacheKey(s.node)
 var answer=evaluations[current] ?? []
 if answer.isEmpty && !p.terminal && s.repetitions<5{
 answer=await Searcher.shared.run(root:s.nodes[0].fen,path:path,at:p,preset:preset)
 }
 guard !Task.isCancelled else{return}
 lines=answer;token=key
 if evaluations.count>=96 {evaluations.removeAll()}
 evaluations[current]=answer
 guard let parent=s.node.parent,let ply=s.node.ply,let before=Position(fen:s.nodes[parent].fen),let reading=Reading(p,answer,draw:s.repetitions>=5) else{return}
 let previous=cacheKey(s.nodes[parent])
 var prior=evaluations[previous] ?? []
 if prior.isEmpty {prior=await Searcher.shared.run(root:s.nodes[0].fen,path:Array(path.dropLast()),at:before,preset:preset)}
 guard !Task.isCancelled else{return}
 evaluations[previous]=prior
 let opening=openingName(s.path.map{s.nodes[$0]})
 grades[current]=Assessment.grade(before,ply,p,prior,reading,book:opening.hasPrefix("Exact") || opening.hasPrefix("Position match"))
 }.onChange(of:id){ob_stop()}.onDisappear{ob_stop()}
 }
 }.scrollDismissesKeyboard(.interactively).background{Folio()}.navigationTitle(s.title)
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
 .toolbar{
 ToolbarItem(placement:.topBarLeading){Button("Done"){lib.active=nil}}
 ToolbarItem{Button{command("save")}label:{Image(systemName:s.node.saved ? "bookmark.fill":"bookmark").contentTransition(.symbolEffect(.replace)).symbolEffect(.bounce,value:s.node.saved)}.accessibilityLabel("Bookmark")}
 ToolbarItem{Menu{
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
 } label:{Image(systemName:"ellipsis.circle").accessibilityLabel("Study options")}}
 }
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
 func moveLabel(_ index:Int)->String{
 let n=s.nodes[index]
 guard let k=n.parent,let m=n.ply else{return "Start"}
 let parts=s.nodes[k].fen.split(separator:" ")
 return String(parts[5])+(parts[1]=="w" ? ". ":"… ")+m.san
 }
 var moveStrip:some View{
 let route=s.checkpoint==nil && !s.canonical.isEmpty ? s.canonical:s.path
 let start=max(0,min((route.firstIndex(of:s.cursor) ?? 0)-2,route.count-4))
 return HStack(spacing:4){
 ForEach(Array(route.dropFirst(start).prefix(4)),id:\.self){i in
 Button{go(i)}label:{
 Text(moveLabel(i)).font(.subheadline.weight(.semibold)).lineLimit(1).minimumScaleFactor(0.65)
 .frame(maxWidth:.infinity,minHeight:34).foregroundStyle(i==s.cursor ? Color.paper:Color.ink)
 .background(i==s.cursor ? Color.ink:Color.clear,in:RoundedRectangle(cornerRadius:9))
 }.accessibilityAddTraits(i==s.cursor ? .isSelected:[])
 }
 }.padding(.horizontal,12).frame(height:44)
 }
 var timeline:some View{
 let path=s.checkpoint==nil && !s.canonical.isEmpty ? s.canonical:s.path
 return Menu {
 ForEach(path,id:\.self){i in Button(moveLabel(i)){go(i)}}
 }label:{
 HStack(spacing:8){
 Text(moveLabel(s.cursor)).font(.system(.headline,design:.serif)).monospacedDigit().contentTransition(.numericText())
 Image(systemName:"chevron.down").font(.caption.bold())
 }.minimumScaleFactor(0.65).frame(minHeight:38).foregroundStyle(Color.ink)
 .frame(maxWidth:.infinity,minHeight:48)
 }.accessibilityLabel("Jump to move, "+moveLabel(s.cursor))
 }
 var panelTabs:some View {
 HStack(spacing:0){
 ForEach(0..<4){i in
 Button{change{$0.panel=i}}label:{
 Text(["Coach","Moves","Analysis","Branches"][i])
 .font(.system(.body,design:.serif).weight(s.panel==i ? .semibold:.regular))
 .lineLimit(1).minimumScaleFactor(0.7).frame(maxWidth:.infinity,minHeight:44)
 .overlay(alignment:.bottom){if s.panel==i{Capsule().frame(height:2).matchedGeometryEffect(id:"section",in:underline)}}
 }.accessibilityAddTraits(s.panel==i ? .isSelected:[])
 }
 }.foregroundStyle(Color.ink).overlay(alignment:.bottom){Divider()}.padding(.horizontal,16).glide(s.panel)
 }
 func controls(_ p:Position)->some View{
 HStack(spacing:4){
 Button{command("back")}label:{Image(systemName:"chevron.left").frame(width:44,height:48)}.disabled(s.cursor==0).accessibilityLabel("Previous move")
 timeline
 Button{command("next")}label:{Image(systemName:"chevron.right").frame(width:44,height:48)}.disabled(s.next==nil).accessibilityLabel("Next move")
 Spacer(minLength:0)
 if let next=s.next{
 Button{command("next")}label:{HStack{Text("Play");Text(s.nodes[next].ply?.san ?? "").fontWeight(.bold);Image(systemName:"chevron.right").font(.caption)}.frame(minWidth:62,minHeight:34)}.buttonStyle(PaperButton()).tint(.forest)
 }else if s.cursor==s.canonical.last && Course.all.contains(where:{$0.title==s.title}){
 Button("Practice"){practice=true}.buttonStyle(PaperButton()).controlSize(.large).tint(.forest)
 }else{
 Button("Save position"){command("save")}.buttonStyle(PaperButton()).controlSize(.large).tint(.forest)
 }
 }.lineLimit(1).minimumScaleFactor(0.75).padding(.horizontal,12).padding(.vertical,6)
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
 Text(grade.reason).font(.subheadline).padding(.top,10)
 HStack{
 Button("Engine line"){showAlternative=true}.frame(minHeight:44)
 Spacer()
 Button("Retry",systemImage:"arrow.uturn.backward"){go(parent)}.buttonStyle(.bordered)
 }
 Divider()
 }
 }
 CoachView(position:p,previous:s.node.parent.flatMap{Position(fen:s.nodes[$0].fen)},last:s.node.ply,note:lesson,lines:results,context:s.node.id.uuidString,preview:{preview=$0},command:command,scrollTo:{reader.scrollTo($0,anchor:.top)})
 }
 case 2:
 if !enabled {Button("Evaluate position"){reviewEnabled=true}.buttonStyle(PaperButton())}
 Text("Outbook estimates · Grades use Lichess win chances and published Chess.com loss bands. Special moves are estimates. Depth affects results.").font(.footnote).foregroundStyle(Color.captionInk)
 Picker("Search",selection:$preset){Text("Quick").tag(0);Text("Balanced").tag(1);Text("Deep").tag(2)}
 if enabled && (stopped || token != id) {Button{stopped.toggle()}label:{HStack{if !stopped{ProgressView().controlSize(.small)};Text(stopped ? "Resume analysis":"Stop search")}.frame(minHeight:34)}.buttonStyle(.bordered).glide(stopped)}
 Text("Stockfish · Positive scores favor White. Tap a line to preview it.").font(.footnote).foregroundStyle(Color.captionInk)
 if results.isEmpty && !stopped && token==id{Text("No verified line")}
 ForEach(results.indices,id:\.self){i in
 let c=results[i]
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

