import SwiftUI

private let cream = Color.paper
private let burgundy = Color.ink

private struct IndexTitle:View {
    let name:String
    init(_ name:String){self.name=name}
    var body:some View {
        Text(name).font(.system(size:37,design:.serif)).tracking(-0.8)
            .minimumScaleFactor(0.72).lineLimit(1).accessibilityAddTraits(.isHeader)
    }
}

extension Home {
    var learn:some View {
        ScrollView {
            VStack(alignment:.leading,spacing:16) {
                HStack {
                    IndexTitle("Openings")
                    Spacer()
                    NavigationLink { saved } label:{
                        Image(systemName:"bookmark").frame(width:44,height:44)
                    }.accessibilityLabel("Saved lines")
                }
                NavigationLink { CatalogList(initial:"",open:library.open,practice:{course=$0}) } label:{
                    HStack {
                        Image(systemName:"magnifyingglass")
                        Text("Search 3,865 lines")
                        Spacer()
                        Image(systemName:"arrow.up.right")
                    }.padding(.horizontal,16).frame(minHeight:48)
                        .background(Color.paper.opacity(0.8),in:Capsule())
                        .overlay(Capsule().stroke(Color.ink.opacity(0.22)))
                }
                NavigationLink { if let c=Course.all.first(where:{$0.title==Gambit.title}){CoursePage(course:c,open:library.open,practice:{course=$0})} } label:{
                    HStack{
                        VStack(alignment:.leading,spacing:4){
                            Text("Queen’s Gambit").font(.system(.title2,design:.serif))
                            Text("Practice both sides · Plans and replies").font(.subheadline)
                        }
                        Spacer();Image(systemName:"arrow.up.right")
                    }.padding(16).background(Color.ink.opacity(0.065),in:RoundedRectangle(cornerRadius:18))
                }
                NavigationLink { LearnView(open:library.open,practice:{course=$0},basics:true) } label:{
                    VStack(alignment:.leading,spacing:8) {
                        Text("12 LESSONS").font(.caption.bold()).tracking(1.4)
                        Text("Chess basics").font(.system(.title,design:.serif))
                        Label("Explore",systemImage:"arrow.up.right").font(.subheadline.weight(.medium))
                    }.foregroundStyle(burgundy).padding(20)
                        .frame(maxWidth:.infinity,minHeight:148,alignment:.leading)
                        .background {
                            GeometryReader { g in
                                Plate.queen.resizable().scaledToFill().allowsHitTesting(false)
                                    .frame(width:g.size.width,height:g.size.height).offset(y:28)
                                    .overlay(LinearGradient(colors:[cream,cream.opacity(0.95),.clear],startPoint:.leading,endPoint:UnitPoint(x:0.68,y:0.5)))
                            }.allowsHitTesting(false)
                        }.clipShape(RoundedRectangle(cornerRadius:18)).contentShape(Rectangle())
                }
                HStack {
                    Text("Courses").font(.system(.title2,design:.serif))
                    Spacer()
                    Text("\(Course.all.count) openings").font(.subheadline).foregroundStyle(Color.captionInk)
                }
                VStack(spacing:0) {
                    ForEach(Array(Course.all.enumerated()),id:\.offset){ number,c in
                        Divider()
                        NavigationLink { CoursePage(course:c,open:library.open,practice:{course=$0}) } label:{
                            HStack(spacing:14) {
                                Text(String(format:"%02d",number+1)).font(.system(.title3,design:.serif).italic()).foregroundStyle(Color.captionInk)
                                VStack(alignment:.leading,spacing:5) {
                                    Text(c.title).font(.system(.title3,design:.serif))
                                    Text(c.line.split(separator:" ").prefix(4).joined(separator:" ")).font(.subheadline).foregroundStyle(Color.captionInk)
                                }
                                Spacer(minLength:0)
                                Image(systemName:"chevron.right").font(.subheadline)
                            }.padding(.vertical,15).contentShape(Rectangle())
                        }.accessibilityLabel(c.title)
                    }
                    Text("Draft courses · Independent teaching review pending.").font(.footnote).foregroundStyle(Color.captionInk).padding(.top,12)
                }
            }.padding(.horizontal,24).padding(.vertical,16)
        }.buttonStyle(.plain).foregroundStyle(Color.ink).scrollIndicators(.hidden)
    }

    var laboratory:some View {
        ScrollView {
            VStack(alignment:.leading,spacing:16){
                HStack {
                    IndexTitle("Study lab")
                    Spacer()
                    Button("New board"){library.open("Free study","")}.buttonStyle(PaperButton())
                }
                if let start=Position(fen:startFEN){
                    InteractiveBoard(position:start,flipped:false){ token in
                        var game=Study(title:"Free study",root:startFEN)
                        if game.add(token){library.save(game)}
                    }.boardFinish()
                }
                Text("Play a move to start a study.").font(.system(.body,design:.serif).italic())
                    .frame(maxWidth:.infinity)
                HStack(spacing:12) {
                    NavigationLink{EditorView{library.save(Study(title:"Custom position",root:$0))}}label:{
                        labTool("Set position","slider.horizontal.3","FEN")
                    }
                    NavigationLink{ImportView(open:{library.save($0)})}label:{
                        labTool("Import game","doc.badge.plus","PGN")
                    }
                }
                Divider()
                NavigationLink{GameAnalysisHub()}label:{galleryRow("Analyze game","")}
                NavigationLink{saved}label:{galleryRow("Saved positions","")}
                if !library.all.isEmpty {
                    Text("Recent studies").font(.system(.title2,design:.serif))
                    studies
                }
            }.padding(.horizontal,24).padding(.vertical,16)
        }.buttonStyle(.plain).foregroundStyle(Color.ink).scrollIndicators(.hidden)
    }
    private func labTool(_ title:String,_ icon:String,_ format:String)->some View{
        VStack(alignment:.leading,spacing:10){
            HStack{Image(systemName:icon);Spacer();Text(format).font(.caption.bold()).tracking(1)}
            Text(title).font(.system(.headline,design:.serif)).lineLimit(1).minimumScaleFactor(0.75)
        }.padding(14).frame(maxWidth:.infinity,alignment:.leading)
            .background(Color.sage.opacity(0.08),in:RoundedRectangle(cornerRadius:15))
            .overlay(RoundedRectangle(cornerRadius:15).stroke(Color.sage.opacity(0.18)))
    }

    var play:some View {
        ScrollView {
            VStack(alignment:.leading,spacing:18) {
                NavigationLink{ReviewView()}label:{
                    HStack {
                        VStack(alignment:.leading,spacing:7){
                            Text("REVIEW QUEUE").tracking(1.6).font(.caption.bold())
                            Text(log.dueCount == 0 ? "All caught up" : "\(log.dueCount) due")
                                .font(.system(.title,design:.serif))
                            Text("View schedule  ↗").font(.subheadline.weight(.medium))
                        }
                        Spacer()
                        Image(systemName:"calendar").font(.largeTitle).padding(14)
                            .overlay(Circle().stroke(Color.ink.opacity(0.25)))
                    }.padding(22).foregroundStyle(Color.ink)
                        .background(LinearGradient(colors:[Color.paper,Color(red:0.94,green:0.84,blue:0.74)],startPoint:.topLeading,endPoint:.bottomTrailing),in:RoundedRectangle(cornerRadius:22))
                        .overlay(RoundedRectangle(cornerRadius:22).stroke(Color.ink.opacity(0.14)))
                }
                NavigationLink{GameAnalysisHub()}label:{galleryRow("Analyze game","PGN")}
                IndexTitle("Train a skill")
                LazyVGrid(columns:Array(repeating:GridItem(.flexible()),count:typeSize >= .xxLarge ? 1 : 2),spacing:12){
                    skillLink("Recall","Remember a line","arrow.counterclockwise")
                    skillLink("Reason","Explain a move","text.bubble")
                    skillLink("Adapt","Handle a surprise","arrow.triangle.branch")
                    skillLink("Transfer","Try a new position","square.on.square")
                }
                VStack(spacing:0){
                    Divider()
                    NavigationLink{Chapter{DrillIndex()}.folio().navigationTitle("Tactics")}label:{galleryRow("Tactics & drills","")}
                    Divider()
                    NavigationLink{MetricsView()}label:{galleryRow("Practice history","")}
                }
            }.padding(.horizontal,24).padding(.vertical,20)
        }.buttonStyle(.plain).foregroundStyle(Color.ink).scrollIndicators(.hidden)
    }
    private func skillLink(_ skill:String,_ detail:String,_ icon:String)->some View {
        NavigationLink { TrainingView(initialSkill:skill) } label:{
            VStack(alignment:.leading,spacing:7){
                HStack{Image(systemName:icon).font(.title2);Spacer();Image(systemName:"arrow.up.right").font(.footnote)}
                    .padding(.bottom,10)
                Text(skill).font(.system(.title2,design:.serif))
                Text(detail).font(.subheadline).foregroundStyle(Color.captionInk).fixedSize(horizontal:false,vertical:true).frame(minHeight:36,alignment:.topLeading)
            }.padding(15).frame(maxWidth:.infinity,alignment:.leading)
                .background(Color.paper.opacity(0.85),in:RoundedRectangle(cornerRadius:17))
                .overlay(RoundedRectangle(cornerRadius:17).stroke(Color.ink.opacity(0.16)))
        }
    }
    var personal:some View {
        ScrollView {
            VStack(alignment:.leading,spacing:22) {
                NavigationLink { preferences } label:{
                HStack(spacing:16) {
                    Plate.knight.resizable().scaledToFill().frame(width:86,height:86)
                        .offset(x:-17).background(Color.paper).clipShape(Circle())
                        .overlay(Circle().stroke(Color.ink.opacity(0.16))).accessibilityHidden(true)
                    VStack(alignment:.leading,spacing:5){
                        IndexTitle(playerName.isEmpty ? "My profile" : playerName)
                        Text("Profile & settings  ↗").font(.subheadline.weight(.medium))
                    }
                }.frame(maxWidth:.infinity,alignment:.leading).contentShape(Rectangle())
                }
                WeekStrip(attempts:log.attempts.filter{$0.outcome != "Scheduled"})
                HStack{
                    Text("Daily goal").font(.system(.title3,design:.serif))
                    Spacer()
                    Picker("Daily goal",selection:$minutes){
                        ForEach(Array(Set([15,30,60,minutes])).sorted(),id:\.self){m in Text("\(m) min").tag(m)}
                    }.pickerStyle(.menu).labelsHidden().padding(.horizontal,6).frame(minHeight:44)
                        .background(Color.sage.opacity(0.10),in:Capsule())
                }
                VStack(spacing:0){
                    Divider()
                    NavigationLink{RoadmapPage()}label:{galleryRow("My roadmap","")}
                    Divider()
                    NavigationLink{saved}label:{galleryRow("My repertoire","")}
                    Divider()
                    NavigationLink{storage}label:{galleryRow("Data & backup","")}
                }
            }.padding(.horizontal,24).padding(.vertical,22)
        }.buttonStyle(.plain).foregroundStyle(Color.ink).scrollIndicators(.hidden)
    }
}

private struct WeekStrip:View {
    let attempts:[Attempt]
    var body:some View{
        let calendar=Calendar.current
        let today=calendar.startOfDay(for:Date())
        let days=(-6...0).compactMap{calendar.date(byAdding:.day,value:$0,to:today)}
        let counts=days.map{day in attempts.filter{calendar.isDate($0.date,inSameDayAs:day)}.count}
        let peak=max(1,counts.max() ?? 0)
        let total=counts.reduce(0,+)
        return NavigationLink{MetricsView()}label:{
            VStack(alignment:.leading,spacing:14){
                HStack{Text("Last seven days").font(.system(.title2,design:.serif));Spacer();Image(systemName:"arrow.up.right")}
                Text(total == 0 ? "Your practice will appear here." : "\(total) practice attempts").font(.subheadline)
                HStack(alignment:.bottom,spacing:8){
                    ForEach(days.indices,id:\.self){i in
                        VStack(spacing:10){
                            Capsule().fill(Color.sage.opacity(counts[i]==0 ? 0.2:1))
                                .frame(width:12,height:5+CGFloat(counts[i])/CGFloat(peak)*52)
                            Text(days[i],format:.dateTime.weekday(.narrow)).font(.subheadline.weight(i==days.count-1 ? .bold:.regular))
                        }.frame(maxWidth:.infinity)
                            .accessibilityElement(children:.ignore)
                            .accessibilityLabel(days[i].formatted(.dateTime.weekday(.wide)) + ", \(counts[i]) attempts")
                    }
                }.frame(minHeight:86,alignment:.bottom)
            }.padding(18).background(Color.sage.opacity(0.075),in:RoundedRectangle(cornerRadius:20))
        }
    }
}
