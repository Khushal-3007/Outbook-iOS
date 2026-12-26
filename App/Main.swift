import SwiftUI
@main struct Outbook:App{
 @StateObject var library=Library()
 @StateObject var log=TrainingLog()
 var body:some Scene{WindowGroup{Home().environmentObject(library).environmentObject(log).tint(.sage)}}
}
struct Home:View{
 @EnvironmentObject var library:Library
 @EnvironmentObject var log:TrainingLog
 @AppStorage("welcomeDone") var ready=false
 @AppStorage("minutes") var minutes=15
 @State var tab=Int(ProcessInfo.processInfo.environment["OUTBOOK_TAB"] ?? "0") ?? 0
 @State var course:String?
 @State var reset=false
 var body:some View{
 Group{
 if CommandLine.arguments.contains("-practicePreview"){
 NavigationStack{TrainingView()}
 }else if CommandLine.arguments.contains("-editorPreview"){
 NavigationStack{EditorView{_ in }}
 }else if ready || CommandLine.arguments.contains("-verify"){
 TabView(selection:$tab){
 NavigationStack{today}.tabItem{Label("Today",systemImage:"sun.max")}.tag(0)
 NavigationStack{LearnView(open:library.open,practice:{course=$0})}.tabItem{Label("Learn",systemImage:"book")}.tag(1)
 NavigationStack{List{
 Section("Start exploring"){
 Button{library.open("Free study","")}label:{FeatureBanner("New board","Explore both sides","lightr")}
 NavigationLink{EditorView{library.save(Study(title:"Custom position",root:$0))}}label:{ActionRow("Set up a position","Place pieces or paste a FEN","slider.horizontal.3")}
 }
 NavigationLink("Saved positions & repertoire"){saved}

 Section("Recent studies"){if library.all.isEmpty{Text("Your moves save automatically. Return here to pick up where you left off.").foregroundStyle(.secondary)};studies}
 }.scrollContentBackground(.hidden).background(Color.paper).navigationTitle("Lab")}.tabItem{Label("Lab",systemImage:"square.grid.3x3")}.tag(2)
 NavigationStack{List{
 Section{
 NavigationLink{TrainingView()}label:{FeatureBanner("Opening practice","Find the next move","lightn")}
 }
 Section("Train"){

 NavigationLink{ReviewView()}label:{ActionRow("Review positions",log.dueCount>0 ? "\(log.dueCount) due today":"See upcoming reviews","calendar")}
 }
 Section("Look back"){
 NavigationLink{ImportView{library.save($0)}}label:{ActionRow("Review a game","Paste or open a completed PGN","square.and.arrow.down")}
 NavigationLink{MetricsView()}label:{ActionRow("Practice history","See attempts and hints used","chart.bar")}
 }
 }.scrollContentBackground(.hidden).background(Color.paper).navigationTitle("Play")}.tabItem{Label("Play",systemImage:"play.circle")}.tag(3)
 NavigationStack{List{
 Section("My library"){
 NavigationLink("Bookmarks & repertoire"){saved}
 }
 ProfileSections()
 Section("Data & storage"){
 NavigationLink("Study backup"){ArchiveView()}
 NavigationLink("Offline library"){Text("3,865 Lichess openings · CC0 · 48a8c0e\n8 draft courses · 12 concepts\nStockfish 16 · GPLv3\nDisservin chess-library · MIT").padding()}
 NavigationLink("Manage local data"){Form{Section{Button("Erase all data",role:.destructive){reset=true}}footer:{Text("Erases all studies, notes, practice results, conversations and preferences on this iPhone.")}}.navigationTitle("Local data")}
 }
 }.scrollContentBackground(.hidden).background(Color.paper).navigationTitle("You")}.tabItem{Label("You",systemImage:"person")}.tag(4)
 }
 }else{NavigationStack{WelcomeView{skip in tab=skip ? 1:0;ready=true}}}
 }.glide(tab).glide(ready).glide(minutes).scrollDismissesKeyboard(.interactively).fullScreenCover(isPresented:Binding(get:{library.active != nil},set:{if !$0{library.active=nil}})){
 if let s=library.all.first(where:{$0.id==library.active}){Desk(s:s).alert("Storage",isPresented:failure){Button("OK"){library.error=""}}message:{Text(library.error)}}
 }.sheet(isPresented:Binding(get:{course != nil},set:{if !$0{course=nil}})){NavigationStack{TrainingView(course:course).toolbar{ToolbarItem(placement:.cancellationAction){Button("Done"){course=nil}}}}}
 .confirmationDialog("Erase all studies, profile and progress?",isPresented:$reset){Button("Erase all",role:.destructive){if library.replace([]){log.attempts=[];clearCoachHistory();UserDefaults.standard.removePersistentDomain(forName:Bundle.main.bundleIdentifier!);ready=false}}}
 .alert("Outbook",isPresented:failure){Button("OK"){library.error=""}}message:{Text(library.error)}
 .task{await verify()
 if CommandLine.arguments.contains("-deskPreview"),let first=Course.all.first{
 library.open(first.title,first.line)
 if var d=library.all.first,d.canonical.count>3 {d.cursor=d.canonical[3]
 if CommandLine.arguments.contains("-variation"){_ = d.add("d6")}
 library.save(d)}
 }
 }
 }
 var failure:Binding<Bool>{Binding(get:{!library.error.isEmpty},set:{if !$0{library.error=""}})}
 var studies:some View{ForEach(library.all){s in Button{library.active=s.id}label:{HStack{Diagram(fen:s.node.fen,flipped:s.flipped).frame(width:66,height:66).accessibilityHidden(true).allowsHitTesting(false);VStack(alignment:.leading){Text(s.title).bold();Text((s.node.ply?.san ?? "Start")+" · "+s.touched.formatted(.relative(presentation:.named))).font(.caption)}}}}}
 var saved:some View{List{
 if !library.all.contains(where:{$0.nodes.contains(where:{$0.saved || !$0.side.isEmpty})}){
 ContentUnavailableView("No saved positions",systemImage:"bookmark",description:Text("Open a board and tap the bookmark to save a position here."))
 }
 ForEach(library.all){study in
 ForEach(study.nodes.indices,id:\.self){i in
 let n=study.nodes[i]
 if n.saved || !n.side.isEmpty {Button("\(n.side) \(study.title) · \(n.label) \(n.ply?.san ?? "")"){var d=study;d.jump(i);library.save(d)}}
 }
 }}.navigationTitle("Saved lines")}
 var today:some View{
 let recent=library.all.first
 let first=Course.all.first
 let due=log.dueCount
 return ScrollView{
 VStack(alignment:.leading,spacing:16){
 HStack(alignment:.firstTextBaseline){
 Text("Outbook").font(.system(.largeTitle,design:.serif).bold()).accessibilityAddTraits(.isHeader)
 Spacer()
 Text(Date.now.formatted(.dateTime.weekday(.abbreviated).month(.abbreviated).day())).font(.subheadline.weight(.medium)).foregroundStyle(.secondary)
 }
 VStack(alignment:.leading,spacing:18){
 HStack(alignment:.center,spacing:8){
 intro(recent).frame(maxWidth:.infinity,alignment:.leading)
 cover(recent).shadow(color:.black.opacity(0.24),radius:10,y:6)
 }
 Button{
 if let recent{library.active=recent.id}else if let first{library.open(first.title,first.line)}
 }label:{
 HStack{Text(recent==nil ? "Start lesson":"Resume study");Spacer();Image(systemName:"arrow.right")}.font(.headline).padding(.horizontal,6).frame(minHeight:28)
 }.buttonStyle(.borderedProminent).controlSize(.large).tint(.white).foregroundStyle(Color.forest)
 }.padding(18).background(LinearGradient(colors:[Color.forest,Color(red:0.08,green:0.13,blue:0.25)],startPoint:.topLeading,endPoint:.bottomTrailing),in:RoundedRectangle(cornerRadius:30))
 VStack(alignment:.leading,spacing:12){
 HStack{
 Text("Your plan").font(.system(.title2,design:.serif).bold()).accessibilityAddTraits(.isHeader)
 Spacer()
 Menu{
 Picker("Daily goal",selection:$minutes){
 ForEach([15,30,60],id:\.self){Text("\($0) minutes").tag($0)}
 if ![15,30,60].contains(minutes){Text("\(minutes) minutes").tag(minutes)}
 }
 }label:{Label("\(minutes) min goal",systemImage:"clock").font(.subheadline.weight(.medium)).frame(minHeight:44)}
 }
 VStack(spacing:0){
 if due>0{NavigationLink{ReviewView()}label:{ActionRow("Review \(due) due","Revisit positions from earlier sessions","clock.arrow.circlepath",true)};Divider()}
 NavigationLink{TrainingView()}label:{ActionRow("Practice an opening","Test your memory on the board","scope",true)}
 Divider()
 Button{tab=1}label:{ActionRow("Browse lessons","Openings and chess basics","book",true)}
 }.padding(.horizontal,16).background(.background,in:RoundedRectangle(cornerRadius:20))
 }
 if library.all.count>1{
 HStack{Text("Other studies").font(.title2.bold());Spacer();Button("View all"){tab=2}.frame(minHeight:44)}
 ForEach(library.all.dropFirst().prefix(3)){d in Button{library.active=d.id}label:{ActionRow(d.title,d.touched.formatted(.relative(presentation:.named)),"clock",true)}}
 }else{
 Button{tab=2}label:{ActionRow("Explore freely","Try your own moves in the Lab","square.grid.3x3",true)}
 }
 }.padding(.horizontal,16).padding(.top,12).padding(.bottom,30)
 }.background(Color.paper).navigationBarTitleDisplayMode(.inline).toolbar(.hidden,for:.navigationBar)
 }
 func intro(_ recent:Study?)->some View{
 VStack(alignment:.leading,spacing:8){
 Text(recent==nil ? "FIRST LESSON":"CONTINUE").font(.caption.bold()).tracking(1.3).foregroundStyle(Color(red:0.80,green:0.87,blue:1))
 Text(recent?.title ?? "Italian Game").font(.system(.title,design:.serif).bold()).foregroundStyle(.white)
 Text(recent.map{($0.node.ply?.san ?? "Start")+" · "+($0.node.fen.contains(" w ") ? "White to move":"Black to move")} ?? "Develop your pieces\nand control the center.").font(.subheadline).foregroundStyle(.white.opacity(0.86)).fixedSize(horizontal:false,vertical:true)
 }
 }
 func cover(_ recent:Study?)->some View{
 Diagram(fen:recent?.node.fen ?? "r1bqkbnr/pppp1ppp/2n5/4p3/2B1P3/5N2/PPPP1PPP/RNBQK2R b KQkq - 3 3",flipped:recent?.flipped ?? false).frame(width:108,height:108).accessibilityHidden(true).allowsHitTesting(false)
 }
}
struct ActionRow:View{
 let title:String,detail:String,icon:String,arrow:Bool
 init(_ title:String,_ detail:String,_ icon:String,_ arrow:Bool=false){self.title=title;self.detail=detail;self.icon=icon;self.arrow=arrow}
 var body:some View{
 HStack(spacing:13){
 Image(systemName:icon).font(.title3.weight(.medium)).foregroundStyle(Color.sage).frame(width:38,height:38).background(Color.sage.opacity(0.11),in:Circle()).accessibilityHidden(true)
 VStack(alignment:.leading,spacing:4){Text(title).font(.headline).foregroundStyle(Color.primary);Text(detail).font(.subheadline).foregroundStyle(Color.secondary)}
 Spacer(minLength:0)
 if arrow{Image(systemName:"chevron.right").font(.caption.bold()).foregroundStyle(.secondary)}
 }.multilineTextAlignment(.leading).padding(.vertical,15).contentShape(Rectangle()).accessibilityElement(children:.combine)
 }
}
func verify() async{
 guard CommandLine.arguments.contains("-verify") else{return}
 var s=Study(title:"Italian",root:startFEN)
 for t in ["e4","e5","Nf3","Nc6","Bc4"]{precondition(s.add(t))}
 s.canonical=s.path;s.cursor=3
 for t in ["d6","d4","exd4"]{precondition(s.add(t))}
 s.jump(7);precondition(s.add("Nf6"));s.jump(3);precondition(s.add("f6"));s.resume()
 let valid=s.cursor==3 && s.valid && s.nodes[3].children.count==3
 let lines=await Searcher.shared.run(root:startFEN,path:["e2e4","e7e5","g1f3"],at:Position(fen:s.node.fen)!,preset:0)
 let report="branch \(valid) coach \(verifyCoach()) pgn \(verifyPGN()) courses \(Course.all.count) diagnostics \(Drill.checks.allSatisfy{$0.position?.play($0.answer) != nil}) bestmove \(lines.first?.san.joined(separator:" ") ?? "missing")"
 try? report.write(to:URL.documentsDirectory.appending(path:"report.log"),atomically:true,encoding:.utf8)
}




struct FeatureBanner:View{
 let title:String,detail:String,key:String
 init(_ title:String,_ detail:String,_ key:String){self.title=title;self.detail=detail;self.key=key}
 var body:some View{
 HStack{
 VStack(alignment:.leading,spacing:6){
 Text(title).font(.system(.title2,design:.serif).bold())
 Text(detail).font(.subheadline).opacity(0.86)
 }.foregroundStyle(.white)
 Spacer()
 if let image=chessSprites[key]{Image(uiImage:image).resizable().scaledToFit().frame(width:64,height:64).accessibilityHidden(true)}
 }.padding(16).background(Color.forest,in:RoundedRectangle(cornerRadius:20)).padding(.vertical,4)
 }
}
