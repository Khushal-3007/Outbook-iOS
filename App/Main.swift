import SwiftUI
@main struct Outbook:App{
 init() {
    let bar = UINavigationBar.appearance()
    let ink = UIColor { traits in
        traits.userInterfaceStyle == .dark ? UIColor(red:1,green:0.92,blue:0.84,alpha:1) : UIColor(red:0.24,green:0.065,blue:0.14,alpha:1)
    }
    func heading(_ size: CGFloat) -> [NSAttributedString.Key:Any] {
        let font = UIFont.systemFont(ofSize:size,weight:.semibold)
        let descriptor = font.fontDescriptor.withDesign(.serif) ?? font.fontDescriptor
        return [.font:UIFont(descriptor:descriptor,size:size), .foregroundColor:ink]
    }
    bar.largeTitleTextAttributes = heading(34)
    bar.titleTextAttributes = heading(18)
 }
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
 NavigationLink("Manage local data"){Form{Section{Button("Erase all data",role:.destructive){reset=true}}footer:{Text("Erases all studies, notes, practice results, conversations and preferences on this iPhone.")}}.scrollContentBackground(.hidden).background(Color.paper).navigationTitle("Local data")}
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
 }}.scrollContentBackground(.hidden).background(Color.paper).navigationTitle("Saved lines")}
 var today: some View {
    let recent = library.all.first
    let lesson = recent == nil ? Course.all.first : Course.all.first { $0.title == recent?.title }
    let step = recent.flatMap { $0.canonical.firstIndex(of: $0.cursor) }
    let plum = Color(red: 0.24, green: 0.065, blue: 0.14)
    let paper = Color(red: 1, green: 0.96, blue: 0.91)
    return GeometryReader { geo in
        ScrollView {
            VStack(alignment: .leading, spacing: 8) {
                VStack(alignment: .leading, spacing: 6) {
                Text("Outbook").font(.system(.largeTitle, design: .serif).bold())
                HStack(spacing: 0) {
                    ForEach(0..<5) { index in
                        if index != 0 { Spacer(minLength: 2) }
                        Button { tab = index } label: {
                            Text(["Today","Learn","Lab","Play","You"][index])
                                .font(.body.weight(index == 0 ? .semibold : .regular))
                                .lineLimit(1).minimumScaleFactor(0.7)
                                .frame(minWidth: 44, minHeight: 44)
                                .overlay(alignment: .bottom) { if index == 0 { Rectangle().frame(height: 2) } }
                        }.accessibilityAddTraits(index == 0 ? .isSelected : [])
                    }
                }.padding(.bottom, 12)
                Text(recent?.title ?? lesson?.title ?? "Openings")
                    .font(.system(size: 48, weight: .regular, design: .serif))
                    .tracking(-1).lineLimit(3).minimumScaleFactor(0.65)
                    .frame(maxWidth: geo.size.width * 0.53, alignment: .leading)
                    .accessibilityAddTraits(.isHeader)
                if let recent, let step, recent.canonical.count > 1 {
                    Text("Step \(step) of \(recent.canonical.count - 1)")
                } else {
                    Text(recent.map { $0.node.fen.contains(" w ") ? "White to move" : "Black to move" } ?? "First lesson")
                }
                }.shadow(color:paper.opacity(0.94),radius:3)
                Spacer(minLength: 64)
                Button {
                    if let recent { library.active = recent.id }
                    else if let lesson { library.open(lesson.title,lesson.line) }
                    else { tab = 1 }
                } label: {
                    HStack(spacing: 16) {
                        Text(recent == nil ? "Start lesson" : "Resume")
                        Image(systemName: "arrow.right")
                    }.font(.system(.title3,design:.serif)).padding(.horizontal,32)
                        .frame(minHeight:52).background(plum,in:Capsule()).foregroundStyle(paper)
                }.frame(maxWidth:.infinity).padding(.bottom,8)
                VStack(spacing:0) {
                Menu {
                    NavigationLink("Practice an opening") { TrainingView() }
                    Picker("Daily goal",selection:$minutes) {
                        ForEach(Array(Set([15,30,60,minutes])).sorted(),id:\.self) { m in Text("\(m) minutes").tag(m) }
                    }
                } label: { galleryRow("Daily plan","\(minutes) min") }
                Divider().overlay(plum.opacity(0.25))
                NavigationLink { ReviewView() } label: { galleryRow("Reviews","\(log.dueCount) due") }
                Divider().overlay(plum.opacity(0.25))
                if let lesson {
                    let note = step.flatMap { $0 > 0 && $0 <= lesson.notes.count ? lesson.notes[$0-1] : nil } ?? lesson.overview
                    Text(note).font(.system(.body,design:.serif).italic()).multilineTextAlignment(.center)
                        .frame(maxWidth:.infinity).padding(.vertical,12)
                }
                }.padding(.horizontal,18).padding(.vertical,4)
                .background(paper.opacity(0.91),in:RoundedRectangle(cornerRadius:20))
            }.buttonStyle(.plain).foregroundStyle(plum).tint(plum)
            .padding(.horizontal,24).padding(.top,8).padding(.bottom,12).frame(minHeight:geo.size.height)
        }.scrollIndicators(.hidden)
    }
    .background {
        GalleryBackground(active:tab == 0 && library.active == nil && course == nil)
        LinearGradient(colors:[paper.opacity(0.20),.clear], startPoint:.top,endPoint:UnitPoint(x:0.5,y:0.22))
            .ignoresSafeArea()
    }
    .toolbar(.hidden,for:.navigationBar,.tabBar)
 }
 func galleryRow(_ title:String,_ value:String) -> some View {
    HStack {
        Text(title).font(.system(.title3,design:.serif))
        Spacer()
        Text(value)
        Image(systemName:"arrow.up.right")
    }.frame(maxWidth:.infinity,minHeight:52).contentShape(Rectangle())
 }

}
struct ActionRow:View{
 let title:String,detail:String,icon:String,arrow:Bool
 init(_ title:String,_ detail:String,_ icon:String,_ arrow:Bool=false){self.title=title;self.detail=detail;self.icon=icon;self.arrow=arrow}
 var body:some View{
 HStack(spacing:13){
 Image(systemName:icon).font(.title3.weight(.medium)).foregroundStyle(Color.sage).frame(width:38,height:38).background(Color.sage.opacity(0.11),in:Circle()).accessibilityHidden(true)
 VStack(alignment:.leading,spacing:4){Text(title).font(.system(.headline,design:.serif)).foregroundStyle(Color.primary);Text(detail).font(.subheadline).foregroundStyle(Color.secondary)}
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
 }.padding(16).background(LinearGradient(colors:[Color.forest,Color(red:0.16,green:0.08,blue:0.12)],startPoint:.topLeading,endPoint:.bottomTrailing),in:RoundedRectangle(cornerRadius:18)).padding(.vertical,4)
 }
}
