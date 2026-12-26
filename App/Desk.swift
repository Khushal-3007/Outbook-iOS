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
 Text(p.white ? "White to move":"Black to move").bold()
 Text(p.state)
 Spacer()
 Button("Flip",systemImage:"arrow.triangle.2.circlepath"){change{$0.flipped.toggle()}}.labelStyle(.iconOnly)
 }.padding(.horizontal,4)
 if s.repetitions>=5 {Text("Draw by fivefold repetition")}
 else if s.repetitions>=3 || (Int(p.fen.components(separatedBy:" ")[4]) ?? 0)>=100 {Text("Draw claim available")}
 if p.terminal || s.repetitions>=5 {Diagram(fen:p.fen,flipped:s.flipped)}
 else {InteractiveBoard(position:p,flipped:s.flipped,last:s.node.ply?.uci ?? ""){m in change{_=$0.add(m)}}}
 controls(p)
 if s.checkpoint != nil {
 Button("Return to lesson",systemImage:"arrow.uturn.backward"){command("return")}.buttonStyle(.borderedProminent)
 Text("Exploring • Progress paused").font(.caption)
 }
 Text(openingName(s.path.map{s.nodes[$0]})).font(.footnote.bold()).foregroundStyle(Color.sage)
 Picker("Panel",selection:Binding(get:{s.panel},set:{i in change{$0.panel=i}})){
 Text("Coach").tag(0);Text("Moves").tag(1);Text("Analysis").tag(2);Text("Branches").tag(3)
 }.pickerStyle(.segmented)
 panel(p)
 }.padding(.horizontal,14).padding(.bottom,36)
 .task(id:id){
 guard phase == .active,!stopped,s.repetitions<5 else{return}
 let key=id
 let answer=await Searcher.shared.run(root:s.nodes[0].fen,path:s.path.compactMap{s.nodes[$0].ply?.uci},at:p,preset:preset)
 if !Task.isCancelled{lines=answer;token=key}
 }.onChange(of:id){ob_stop()}.onDisappear{ob_stop()}
 }
 }.background(Color.paper).navigationTitle(s.title).navigationBarTitleDisplayMode(.inline)
 .toolbar{
 ToolbarItem(placement:.topBarLeading){Button("Done"){lib.active=nil}}
 ToolbarItem{Button("Bookmark",systemImage:s.node.saved ? "bookmark.fill":"bookmark"){command("save")}}
 ToolbarItem{Menu{
 ShareLink("Share PGN",item:s.pgn)
 Button("Copy FEN"){UIPasteboard.general.string=s.node.fen}
 Button("Add to White repertoire"){change{$0.nodes[s.cursor].side="White"}}
 Button("Add to Black repertoire"){change{$0.nodes[s.cursor].side="Black"}}
 Button("Remove from repertoire"){change{$0.nodes[s.cursor].side=""}}
 } label:{Image(systemName:"ellipsis.circle")}}
 }
 .alert("Save position",isPresented:$edit){
 TextField("Label",text:$label);TextField("Notes",text:$note)
 Button("Save"){change{$0.nodes[s.cursor].saved=true;$0.nodes[s.cursor].label=label;$0.nodes[s.cursor].note=note}}
 Button("Cancel",role:.cancel){}
 }
 .sheet(isPresented:Binding(get:{!preview.isEmpty},set:{if !$0{preview=[]}})){
 var draft:Study {var d=s;for m in preview{if !d.add(m){break}};return d}
 VStack{Text("Line preview").font(.title2.bold());Diagram(fen:draft.node.fen,flipped:s.flipped);Text(draft.path.suffix(preview.count).compactMap{draft.nodes[$0].ply?.san}.joined(separator:" "))
 Button("Explore line"){lib.save(draft);preview=[]}.buttonStyle(.borderedProminent);Button("Close"){preview=[]}}.padding()
 }
 }
 }
 func controls(_ p:Position)->some View{
 HStack{
 Button("First",systemImage:"backward.end.fill"){go(0)}
 Spacer();Button("Previous",systemImage:"chevron.left"){command("back")}.disabled(s.cursor==0)
 Spacer();Menu{
 ForEach(p.moves,id:\.self){m in Button(m.san){change{_=$0.add(m.uci)}}}
 }label:{Text(s.node.ply?.san ?? "Start").bold().frame(minWidth:65)}
 Spacer();Button("Next",systemImage:"chevron.right"){command("next")}.disabled(s.next==nil)
 Spacer();Button("Last",systemImage:"forward.end.fill"){var d=s;while let i=d.next{d.jump(i)};lib.save(d)}
 }.labelStyle(.iconOnly).padding(.horizontal,12).frame(minHeight:44).background(.background,in:Capsule())
 }
 @ViewBuilder func panel(_ p:Position)->some View{
 switch s.panel{
 case 0:
 CoachView(position:p,previous:s.node.parent.flatMap{Position(fen:s.nodes[$0].fen)},last:s.node.ply,note:lesson,lines:results,context:s.node.id.uuidString,preview:{preview=$0},command:command)
 case 2:
 Picker("Search",selection:$preset){Text("Quick").tag(0);Text("Balanced").tag(1);Text("Deep").tag(2)}
 Button(stopped ? "Restart":"Stop search"){stopped.toggle()}
 Text("Stockfish 16 · White perspective").font(.caption)
 if results.isEmpty && !stopped{Text(token==id ? "No verified line":"Analyzing…")}
 ForEach(results.indices,id:\.self){i in
 let c=results[i]
 Button("\(c.score)  ·  Depth \(c.depth)   "+c.san.joined(separator:" ")){preview=c.uci}.multilineTextAlignment(.leading)
 }
 default:
 if let i=comparison{HStack{Diagram(fen:s.node.fen,flipped:s.flipped);Diagram(fen:s.nodes[i].fen,flipped:s.flipped)};Button("Close comparison"){comparison=nil}}
 LazyVStack(alignment:.leading){
 ForEach(s.panel==1 ? s.path:Array(s.nodes.indices),id:\.self){i in
 let n=s.nodes[i]
 HStack{
 Button("\(i==s.cursor ? "● ":"")\(i)  \(n.ply?.san ?? "Start")  \(n.label)"){go(i)}
 Spacer()
 if let k=n.parent{Button("From \(k)"){go(k)}}
 Button("Compare"){comparison=i}
 }.frame(minHeight:44)
 if !n.note.isEmpty{Text(n.note).font(.footnote)}
 Divider()
 }
 }
 }
 }
}

