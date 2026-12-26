import SwiftUI
struct Desk:View{
 @EnvironmentObject var lib:Library
 let s:Study
 init(s:Study){self.s=s}
 @State private var lines=[Candidate]()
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
 ScrollView{
 if let p=Position(fen:s.node.fen){
 VStack(alignment:.leading,spacing:10){
 HStack{
 HStack(spacing:7){
 Circle().fill(p.white ? Color.white:Color.black).overlay(Circle().stroke(.gray,lineWidth:1)).frame(width:14,height:14)
 Text(p.white ? "White to move":"Black to move").font(.subheadline.bold())
 }
 if !p.state.isEmpty{Text(p.state).font(.caption.bold())}
 Spacer()
 Button{change{$0.flipped.toggle()}}label:{Label("Flip",systemImage:"arrow.triangle.2.circlepath").font(.subheadline).frame(minWidth:64,minHeight:44)}
 }.padding(.horizontal,4)
 if s.repetitions>=5 {Text("Draw by fivefold repetition")}
 else if s.repetitions>=3 || (Int(p.fen.components(separatedBy:" ")[4]) ?? 0)>=100 {Text("Draw claim available")}
 if p.terminal || s.repetitions>=5 {Diagram(fen:p.fen,flipped:s.flipped)}
 else {InteractiveBoard(position:p,flipped:s.flipped,last:s.node.ply?.uci ?? ""){m in change{_=$0.add(m)}}}
 if s.checkpoint != nil {
 Button{command("return")}label:{Label("Return to lesson",systemImage:"arrow.uturn.backward").frame(maxWidth:.infinity,minHeight:32)}.buttonStyle(.borderedProminent)
 }
 if let i=s.canonical.firstIndex(of:s.cursor),s.checkpoint==nil{
 ProgressView(value:Double(i),total:Double(max(1,s.canonical.count-1))).accessibilityLabel("Lesson progress")
 }
 HStack{
 Text(s.checkpoint != nil ? "Exploring a variation" : s.canonical.isEmpty ? "Free study" : (s.cursor==s.canonical.last ? "End of line" : s.cursor==0 ? "Starting position" : "Step \(s.path.count-1) of \(s.canonical.count-1)")).font(.subheadline.bold())
 Spacer()
 Text(moveLabel(s.cursor)).font(.subheadline.monospaced().bold()).foregroundStyle(Color.sage)
 }
 if s.path.count==1{Text(s.next==nil ? "Tap a piece, then a highlighted square. You can also drag.":"Tap Next to follow the lesson, or make your own move to explore.").font(.subheadline).foregroundStyle(.secondary)}
 Picker("Panel",selection:Binding(get:{s.panel},set:{i in change{$0.panel=i}})){
 Text("Coach").tag(0);Text("Moves").tag(1);Text("Analysis").tag(2);Text("Branches").tag(3)
 }.pickerStyle(.segmented)
 panel(p).padding(14).background(.background,in:RoundedRectangle(cornerRadius:18))
 Text(openingName(s.path.map{s.nodes[$0]})).font(.footnote).foregroundStyle(.secondary)
 }.padding(.horizontal,14).padding(.bottom,36)
 .task(id:id){
 guard phase == .active,!stopped,s.repetitions<5 else{return}
 let key=id
 let answer=await Searcher.shared.run(root:s.nodes[0].fen,path:s.path.compactMap{s.nodes[$0].ply?.uci},at:p,preset:preset)
 if !Task.isCancelled{lines=answer;token=key}
 }.onChange(of:id){ob_stop()}.onDisappear{ob_stop()}
 }
 }.safeAreaInset(edge:.bottom,spacing:0){
 if let p=Position(fen:s.node.fen){controls(p)}
 }.scrollDismissesKeyboard(.interactively).background(Color.paper).navigationTitle(s.title).navigationBarTitleDisplayMode(.inline)
 .toolbar{
 ToolbarItem(placement:.topBarLeading){Button("Done"){lib.active=nil}}
 ToolbarItem{Button("Bookmark",systemImage:s.node.saved ? "bookmark.fill":"bookmark"){command("save")}}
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
 Button("Save"){change{$0.nodes[s.cursor].saved=true;$0.nodes[s.cursor].label=label;$0.nodes[s.cursor].note=note}}
 Button("Cancel",role:.cancel){}
 }
 .sheet(isPresented:$practice){NavigationStack{TrainingView(course:s.title).toolbar{ToolbarItem(placement:.cancellationAction){Button("Done"){practice=false}}}}}
 .sheet(isPresented:Binding(get:{!preview.isEmpty},set:{if !$0{preview=[]}})){
 var draft:Study {var d=s;for m in preview{if !d.add(m){break}};return d}
 VStack{Text("Line preview").font(.title2.bold());Diagram(fen:draft.node.fen,flipped:s.flipped);Text(draft.path.suffix(preview.count).compactMap{draft.nodes[$0].ply?.san}.joined(separator:" "))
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
 func controls(_ p:Position)->some View{
 HStack(spacing:10){
 Button{command("back")}label:{Image(systemName:"chevron.left").frame(width:48,height:48).background(Color.sage.opacity(0.1),in:Circle())}.disabled(s.cursor==0).accessibilityLabel("Previous move")
 Menu{
 ForEach(p.moves,id:\.self){m in Button(m.san){change{_=$0.add(m.uci)}}}
 }label:{Label("Legal moves",systemImage:"list.bullet").font(.subheadline.weight(.medium)).frame(maxWidth:.infinity,minHeight:48).contentShape(Rectangle())}.disabled(p.terminal || s.repetitions>=5)
 if s.next != nil{
 Button{command("next")}label:{HStack{Text("Next");Image(systemName:"chevron.right")}.font(.headline).frame(minWidth:76,minHeight:32)}.buttonStyle(.borderedProminent)
 }else if s.cursor==s.canonical.last && Course.all.contains(where:{$0.title==s.title}){
 Button("Practice"){practice=true}.buttonStyle(.borderedProminent).controlSize(.large)
 }else{
 Button("Save"){command("save")}.buttonStyle(.bordered).controlSize(.large)
 }
 }.padding(.horizontal,18).padding(.vertical,8).background(.regularMaterial)
 }
 @ViewBuilder func panel(_ p:Position)->some View{
 switch s.panel{
 case 0:
 CoachView(position:p,previous:s.node.parent.flatMap{Position(fen:s.nodes[$0].fen)},last:s.node.ply,note:lesson,lines:results,context:s.node.id.uuidString,preview:{preview=$0},command:command)
 case 2:
 Picker("Search",selection:$preset){Text("Quick").tag(0);Text("Balanced").tag(1);Text("Deep").tag(2)}
 if stopped || token != id {Button(stopped ? "Resume analysis":"Stop search"){stopped.toggle()}.buttonStyle(.bordered)}
 Text("Stockfish · Positive scores favor White. Tap a line to preview it.").font(.footnote).foregroundStyle(.secondary)
 if results.isEmpty && !stopped{Text(token==id ? "No verified line":"Analyzing…")}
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

