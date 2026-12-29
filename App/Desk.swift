import SwiftUI
struct Desk:View{
 @EnvironmentObject var lib:Library
 @Environment(\.accessibilityReduceMotion) var reduceMotion
 let s:Study
 init(s:Study){self.s=s}
 @State private var lines=[Candidate]()
 @State private var previousMark:Node?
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
 var id:String{"\(s.node.id)-\(preset)-\(stopped)-\(phase)"}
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
 let boardSize=max(1,min(geo.size.width-32,geo.size.height*0.50))
 VStack(spacing:0){
 HStack(spacing:8){
 Circle().fill(p.white ? Color.white:Color.black).overlay(Circle().stroke(.gray,lineWidth:1)).frame(width:13,height:13)
 Text(p.white ? "White to move":"Black to move").font(.subheadline.bold())
 if !p.state.isEmpty{Text(p.state).font(.caption.bold())}
 Spacer()
 if let i=s.canonical.firstIndex(of:s.cursor),s.checkpoint==nil{Text("\(i) / \(s.canonical.count-1)").monospacedDigit().foregroundStyle(.secondary)}
 Button{change{$0.flipped.toggle()}}label:{Image(systemName:"arrow.triangle.2.circlepath").frame(width:44,height:44)}.accessibilityLabel("Flip board")
 }.padding(.leading,20).padding(.trailing,9)
 if s.repetitions>=5 {Text("Draw by fivefold repetition")}
 else if s.repetitions>=3 || (Int(p.fen.components(separatedBy:" ")[4]) ?? 0)>=100 {Text("Draw claim available")}
 Group{
 if p.terminal || s.repetitions>=5 {Diagram(fen:p.fen,flipped:s.flipped)}
 else {InteractiveBoard(position:p,flipped:s.flipped,last:s.node.ply?.uci ?? ""){m in change{_=$0.add(m)}}}
 }.frame(width:boardSize).boardFinish()
 HStack(spacing:0){
 Button{command("back")}label:{Image(systemName:"chevron.left").frame(width:44,height:48).contentShape(Rectangle())}.disabled(s.cursor==0).accessibilityLabel("Previous move")
 timeline
 Button{command("next")}label:{Image(systemName:"chevron.right").frame(width:44,height:48).contentShape(Rectangle())}.disabled(s.next==nil).accessibilityLabel("Next move")
 }.padding(.horizontal,6)

 if s.checkpoint != nil {
 Button{command("return")}label:{Label("Return to lesson",systemImage:"arrow.uturn.backward").font(.subheadline.bold()).frame(maxWidth:.infinity,minHeight:44).background(Color.sage.opacity(0.12),in:Capsule())}.padding(.horizontal)
 }
 ScrollViewReader{reader in
 ScrollView{
 VStack(alignment:.leading,spacing:3){
 Color.clear.frame(height:0).id("top")
 if s.panel != 0{
 Button("Back to coach",systemImage:"chevron.left"){change{$0.panel=0}}.frame(minHeight:44)
 }
 panel(p)
 Text(openingName(s.path.map{s.nodes[$0]})).font(.footnote).foregroundStyle(.secondary)
 }.padding(.horizontal,20).padding(.bottom,22).frame(maxWidth:.infinity,alignment:.leading)
 }.onChange(of:s.cursor){reader.scrollTo("top",anchor:.top)}.onChange(of:s.panel){reader.scrollTo("top",anchor:.top)}
 }.background(Color.paper.opacity(0.94),in:RoundedRectangle(cornerRadius:20)).overlay(RoundedRectangle(cornerRadius:20).stroke(Color.sage.opacity(0.18))).shadow(color:Color.forest.opacity(0.09),radius:8,y:4).padding(.horizontal,16).glide(s.panel)
 controls(p)

 }
 .task(id:id){
 guard phase == .active,!stopped,s.repetitions<5 else{return}
 let key=id
 let answer=await Searcher.shared.run(root:s.nodes[0].fen,path:s.path.compactMap{s.nodes[$0].ply?.uci},at:p,preset:preset)
 if !Task.isCancelled{lines=answer;token=key}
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
 .sheet(isPresented:$practice){NavigationStack{TrainingView(course:s.title).toolbar{ToolbarItem(placement:.cancellationAction){Button("Done"){practice=false}}}}}
 .sheet(isPresented:Binding(get:{!preview.isEmpty},set:{if !$0{preview=[]}})){
 var draft:Study {var d=s;for m in preview{if !d.add(m){break}};return d}
 VStack{Text("Line preview").font(.system(.title2,design:.serif).bold());Diagram(fen:draft.node.fen,flipped:s.flipped);Text(draft.path.suffix(preview.count).compactMap{draft.nodes[$0].ply?.san}.joined(separator:" "))
 Button("Explore line"){lib.save(draft);preview=[]}.buttonStyle(.borderedProminent);Button("Close"){preview=[]}}.padding()
 }
 }
 }
 func moveLabel(_ index:Int)->String{
 let n=s.nodes[index]
 guard let k=n.parent,let m=n.ply else{return "Start"}
 let parts=s.nodes[k].fen.split(separator:" ")
 return String(parts[5])+(parts[1]=="w" ? ". ":"… ")+m.san
 }
 var timeline:some View{
 let path=s.checkpoint==nil && !s.canonical.isEmpty ? s.canonical:s.path
 return Menu {
 ForEach(path,id:\.self){i in Button(moveLabel(i)){go(i)}}
 }label:{
 HStack(spacing:8){
 Text(moveLabel(s.cursor)).font(.system(.headline,design:.serif)).monospacedDigit().contentTransition(.numericText())
 Image(systemName:"chevron.down").font(.caption.bold())
 }.padding(.horizontal,20).frame(minHeight:38).background(Color.forest,in:Capsule()).foregroundStyle(.white)
 .frame(maxWidth:.infinity,minHeight:48)
 }.accessibilityLabel("Jump to move, "+moveLabel(s.cursor))
 }
 func controls(_ p:Position)->some View{
 HStack(spacing:10){
 Menu{
 Picker("Study tools",selection:Binding(get:{s.panel},set:{i in change{$0.panel=i}})){
 Label("Coach",systemImage:"bubble.left").tag(0)
 Label("Move history",systemImage:"clock").tag(1)
 Label("Analysis",systemImage:"chart.bar").tag(2)
 Label("Branches",systemImage:"arrow.triangle.branch").tag(3)
 }
 Menu("Legal moves"){
 ForEach(p.moves,id:\.self){m in Button(m.san){change{_=$0.add(m.uci)}}}
 }.disabled(p.terminal || s.repetitions>=5)
 }label:{Label("Tools",systemImage:"slider.horizontal.3").font(.subheadline.bold()).frame(minWidth:68,minHeight:34)}.buttonStyle(.bordered)
 Spacer()
 Button{change{$0.panel=s.panel==2 ? 0:2}}label:{Image(systemName:s.panel==2 ? "bubble.left":"chart.bar").frame(width:34,height:34)}.buttonStyle(.bordered).accessibilityLabel(s.panel==2 ? "Coach":"Analysis")
 if let next=s.next{
 Button{command("next")}label:{HStack{Text("Play");Text(s.nodes[next].ply?.san ?? "").fontWeight(.bold);Image(systemName:"chevron.right").font(.caption)}.frame(minWidth:90,minHeight:34)}.buttonStyle(.borderedProminent).tint(.forest)
 }else if s.cursor==s.canonical.last && Course.all.contains(where:{$0.title==s.title}){
 Button("Practice"){practice=true}.buttonStyle(.borderedProminent).controlSize(.large).tint(.forest)
 }else{
 Button("Save position"){command("save")}.buttonStyle(.borderedProminent).controlSize(.large).tint(.forest)
 }
 }.lineLimit(1).minimumScaleFactor(0.75).padding(.horizontal,16).padding(.vertical,10)
 }
 @ViewBuilder func panel(_ p:Position)->some View{
 switch s.panel{
 case 0:
 CoachView(position:p,previous:s.node.parent.flatMap{Position(fen:s.nodes[$0].fen)},last:s.node.ply,note:lesson,lines:results,context:s.node.id.uuidString,preview:{preview=$0},command:command)
 case 2:
 Picker("Search",selection:$preset){Text("Quick").tag(0);Text("Balanced").tag(1);Text("Deep").tag(2)}
 if stopped || token != id {Button{stopped.toggle()}label:{HStack{if !stopped{ProgressView().controlSize(.small)};Text(stopped ? "Resume analysis":"Stop search")}.frame(minHeight:34)}.buttonStyle(.bordered).glide(stopped)}
 Text("Stockfish · Positive scores favor White. Tap a line to preview it.").font(.footnote).foregroundStyle(.secondary)
 if results.isEmpty && !stopped && token==id{Text("No verified line")}
 ForEach(results.indices,id:\.self){i in
 let c=results[i]
 Button("\(c.score)  ·  Depth \(c.depth)   "+c.san.joined(separator:" ")){preview=c.uci}.multilineTextAlignment(.leading)
 }
 default:
 if s.panel==3 && s.nodes.count==1{Text("Play a move, go back, then try another reply to create a variation.").foregroundStyle(.secondary)}
 if let i=comparison{HStack{Diagram(fen:s.node.fen,flipped:s.flipped);Diagram(fen:s.nodes[i].fen,flipped:s.flipped)};Button("Close comparison"){comparison=nil}}
 LazyVStack(alignment:.leading){
 ForEach(s.panel==1 ? s.path:Array(s.nodes.indices),id:\.self){i in
 let n=s.nodes[i]
 HStack{
 Button{go(i)}label:{
 VStack(alignment:.leading,spacing:3){
 Text(moveLabel(i)+"  "+n.label).bold()
 if s.panel==3,let parent=n.parent{Text("After "+moveLabel(parent)).font(.caption).foregroundStyle(.secondary)}
 }.frame(maxWidth:.infinity,minHeight:44,alignment:.leading).contentShape(Rectangle())
 }
 Spacer()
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

