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
 @State var tab=0
 @State var course:String?
 @State var reset=false
 var body:some View{
 Group{
 if ready || CommandLine.arguments.contains("-verify"){
 TabView(selection:$tab){
 NavigationStack{today}.tabItem{Label("Today",systemImage:"sun.max")}.tag(0)
 NavigationStack{LearnView(open:library.open,practice:{course=$0})}.tabItem{Label("Learn",systemImage:"book")}.tag(1)
 NavigationStack{List{
 Button("New study",systemImage:"plus"){library.open("Free study","")}
 NavigationLink("Position editor"){EditorView{library.save(Study(title:"Custom position",root:$0))}}
 Section("Studies"){studies}
 }.navigationTitle("Lab")}.tabItem{Label("Lab",systemImage:"square.grid.3x3")}.tag(2)
 NavigationStack{List{
 NavigationLink("Opening practice"){TrainingView()}
 NavigationLink("Review queue"){ReviewView()}
 NavigationLink("Import a completed game"){ImportView{library.save($0)}}
 NavigationLink("Results"){MetricsView()}
 }.navigationTitle("Play")}.tabItem{Label("Play",systemImage:"play.circle")}.tag(3)
 NavigationStack{List{
 ProfileSections()
 NavigationLink("Bookmarks & repertoire"){saved}
 NavigationLink("Study backup"){ArchiveView()}
 NavigationLink("Offline library"){Text("3,865 Lichess openings · CC0 · 48a8c0e\n8 draft courses · 12 concepts\nStockfish 16 · GPLv3\nDisservin chess-library · MIT").padding()}
 Button("Erase local data",role:.destructive){reset=true}
 }.navigationTitle("You")}.tabItem{Label("You",systemImage:"person")}.tag(4)
 }
 }else{NavigationStack{WelcomeView{skip in tab=skip ? 1:0;ready=true}}}
 }.fullScreenCover(isPresented:Binding(get:{library.active != nil},set:{if !$0{library.active=nil}})){
 if let s=library.all.first(where:{$0.id==library.active}){Desk(s:s).alert("Storage",isPresented:failure){Button("OK"){library.error=""}}message:{Text(library.error)}}
 }.sheet(isPresented:Binding(get:{course != nil},set:{if !$0{course=nil}})){NavigationStack{TrainingView(course:course)}}
 .confirmationDialog("Erase all studies, profile and progress?",isPresented:$reset){Button("Erase all",role:.destructive){if library.replace([]){log.attempts=[];clearCoachHistory();UserDefaults.standard.removePersistentDomain(forName:Bundle.main.bundleIdentifier!);ready=false}}}
 .alert("Outbook",isPresented:failure){Button("OK"){library.error=""}}message:{Text(library.error)}
 .task{await verify()}
 }
 var failure:Binding<Bool>{Binding(get:{!library.error.isEmpty},set:{if !$0{library.error=""}})}
 var studies:some View{ForEach(library.all){s in Button{library.active=s.id}label:{HStack{Diagram(fen:s.node.fen,flipped:s.flipped).frame(width:66);VStack(alignment:.leading){Text(s.title).bold();Text(s.node.ply?.san ?? "Start").font(.caption)}}}}}
 var saved:some View{List{ForEach(library.all){study in
 ForEach(study.nodes.indices,id:\.self){i in
 let n=study.nodes[i]
 if n.saved || !n.side.isEmpty {Button("\(n.side) \(study.title) · \(n.label) \(n.ply?.san ?? "")"){var d=study;d.jump(i);library.save(d)}}
 }
 }}.navigationTitle("Saved lines")}
 var today:some View{
 ScrollView{
 VStack(alignment:.leading,spacing:20){
 Text("OUTBOOK   /   "+Date.now.formatted(.dateTime.weekday(.wide)).uppercased()).font(.caption.bold()).tracking(2).foregroundStyle(Color.sage)
 let recent=library.all.first
 let first=Course.all.first
 Button{if let recent{library.active=recent.id}else if let first{library.open(first.title,first.line)}}label:{
 VStack(alignment:.leading,spacing:12){
 Diagram(fen:recent?.node.fen ?? "r1bqkbnr/pppp1ppp/2n5/4p3/2B1P3/5N2/PPPP1PPP/RNBQK2R b KQkq - 3 3",flipped:recent?.flipped ?? false).allowsHitTesting(false)
 HStack{VStack(alignment:.leading){Text(recent==nil ? "Start a lesson":"Continue studying").font(.subheadline).foregroundStyle(.secondary);Text(recent?.title ?? "Italian Game").font(.system(.title,design:.serif).bold())};Spacer();Image(systemName:"arrow.right.circle.fill").font(.largeTitle).foregroundStyle(Color.sage)}
 }.padding(14).background(.background,in:RoundedRectangle(cornerRadius:24))
 }.buttonStyle(.plain)
 HStack{Text("Today's plan").font(.title2.bold());Spacer();Picker("Duration",selection:$minutes){ForEach([15,30,60],id:\.self){Text("\($0) min").tag($0)}}}
 NavigationLink("Review · \(log.dueCount) due"){ReviewView()}
 Divider()
 NavigationLink("Practice openings · \(minutes) min"){TrainingView()}
 NavigationLink("All studies"){List{studies}.navigationTitle("Studies")}
 }.padding(20)
 }.background(Color.paper).navigationTitle("Today")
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



