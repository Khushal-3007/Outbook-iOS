import SwiftUI
import AVFoundation
import Speech

struct WelcomeView: View {
    let finish: (Bool) -> Void
    @State private var stage = 0
    var body: some View {
        Group {
            switch stage {
            case 1:
                Form {
                    PlayerFields()
                    Button("Continue") { stage = 2 }.buttonStyle(.borderedProminent).controlSize(.large)
                    Button("Skip setup and explore Learn") { finish(true) }
                }.scrollContentBackground(.hidden).background(Color.paper).navigationTitle("Your game")
            case 2:
                Form {
                    LearningFields()
                    Section {
                        Button("Try four positions") { stage = 3 }.buttonStyle(.borderedProminent).controlSize(.large)
                        Button("Skip starting check") { stage = 4 }
                    } footer: {
                        Text("A short check covers development, central tension, king safety and checkmate. You can leave at any point.")
                    }
                }.scrollContentBackground(.hidden).background(Color.paper).navigationTitle("Study preferences")
            case 3:
                DiagnosticView { stage = 4 }
            case 4:
                List {
                    Roadmap()
                    Button("Go to Today") { finish(false) }
                    Button("Explore Learn") { finish(true) }
                }.scrollContentBackground(.hidden).background(Color.paper).navigationTitle("Your first plan")
            default:
                ScrollView {
                    VStack(spacing:18) {
                        Text("Outbook")
                            .font(.system(.largeTitle,design:.serif,weight:.bold))
                            .accessibilityAddTraits(.isHeader)
                        Text("Think beyond the book.").font(.headline).foregroundStyle(Color.sage)
                        if let p = Position(fen:startFEN)?.play("e4")?.play("e5")?.play("Nf3") {
                            Diagram(fen:p.fen,flipped:false,last:"g1f3")
                                .frame(maxWidth:246).shadow(color:.black.opacity(0.14),radius:14,y:8).padding(.vertical,18).allowsHitTesting(false)
                                .accessibilityElement(children:.ignore)
                                .accessibilityLabel("Opening position after e4, e5, knight to f3. Black to move.")
                        }
                        Text("Follow an opening, try your own reply and jump back to the lesson anytime.").font(.body)
                        Button { finish(false) } label: {
                            Text("Start learning").frame(maxWidth:.infinity)
                        }.buttonStyle(.borderedProminent).controlSize(.large)
                        Button("Personalize my plan") { stage = 1 }.frame(minHeight:44)
                    }.padding(28).multilineTextAlignment(.center)
                }
                .background(Color.paper)
            }
        }
        .glide(stage).scrollDismissesKeyboard(.interactively)
        .tint(Color.sage)
        .toolbar {
            if stage == 1 || stage == 2 {
                ToolbarItem(placement:.topBarLeading) {
                    Button("Back",systemImage:"chevron.left") { stage -= 1 }
                }
            }
        }
    }
}

private struct PlayerFields: View {
    @AppStorage("playerName") var name = ""
    @AppStorage("playerExperience") var experience = "Unspecified"
    @AppStorage("playerSide") var side = "Either"
    @AppStorage("playerStyle") var style = "Exploring"
    @AppStorage("playerRating") var rating = ""
    @AppStorage("playerSource") var source = ""
    @AppStorage("playerClock") var clock = "Unspecified"

    var body: some View {
        Section {
            TextField("First name",text:$name).textContentType(.givenName)
            Picker("Experience",selection:$experience) {
                ForEach(["Unspecified","Learning the rules","Casual play","Club play","Tournament play"],id:\.self) { Text($0).tag($0) }
            }
            Picker("Preferred side",selection:$side) {
                ForEach(["Either","White","Black"],id:\.self) { Text($0).tag($0) }
            }
            Picker("Playing style",selection:$style) {
                ForEach(["Exploring","Tactical","Positional","Balanced"],id:\.self) { Text($0).tag($0) }
            }
        } footer: {
            Text("Optional. Your changes are saved on this iPhone.")
        }
        Section {
            TextField("Rating",text:Binding(get:{ rating },set:{ value in
                if value.isEmpty { rating = "" }
                else if value.utf8.count <= 4, let n = Int(value), n > 0 { rating = String(n) }
            })).keyboardType(.numberPad)
            TextField("Platform or federation",text:$source)
            Picker("Time control",selection:$clock) {
                ForEach(["Unspecified","Bullet","Blitz","Rapid","Classical","Correspondence"],id:\.self) { Text($0).tag($0) }
            }
        } header: { Text("Self-reported rating") }
          footer: { Text("Leave blank if unknown. Outbook does not fetch ratings or estimate Elo.") }
    }
}

private struct LearningFields: View {
    @AppStorage("minutes") var minutes = 15
    @AppStorage("coachDepth") var depth = 1
    @AppStorage("preset") var preset = 0
    var body: some View {
        Section("Daily plan") {
            Picker("Minutes",selection:$minutes) {
                ForEach([15,30,60],id:\.self) { Text("\($0)").tag($0) }
                if ![15,30,60].contains(minutes) { Text("\(minutes)").tag(minutes) }
            }.pickerStyle(.segmented)
            Stepper("\(minutes) minutes",value:$minutes,in:1...240)
        }
        Section {
            Picker("Explanation depth",selection:$depth) {
                ForEach(1...5,id:\.self) { value in
                    Text(["Quick","Mechanics","Strategy","Alternatives","Advanced"][value-1]).tag(value)
                }
            }
            Picker("Engine search",selection:$preset) {
                Text("Quick").tag(0)
                Text("Balanced").tag(1)
                Text("Deep").tag(2)
            }
        } header: { Text("Local coach") }
          footer: { Text("Deeper analysis uses more battery. You can ask follow-up questions by text or use the microphone when supported.") }
    }
}

private struct Roadmap: View {
    @EnvironmentObject var log: TrainingLog
    @AppStorage("minutes") var minutes = 15
    var body: some View {
        let checks = log.queue.filter { $0.item.skill == "Diagnostic" }
        let needs = checks.filter { $0.outcome != "Correct" || $0.assisted }
        Section("Starting check") {
            if checks.isEmpty {
                Text("Not assessed yet. Start with the center and piece development in Learn.")
            } else {
                Text("\(checks.count) of 4 positions attempted")
                ForEach(checks) { entry in
                    LabeledContent(entry.item.course,value:entry.assisted ? "\(entry.outcome) · Assisted" : entry.outcome)
                }
                Text("These examples give you a starting point. More practice is needed to assess retention.").font(.footnote).foregroundStyle(.secondary)
            }
        }
        Section("Next \(minutes) minutes") {
            if let item = needs.first?.item {
                Text("Revisit \(item.course.lowercased()) in Review. Try the position again without hints.")
            }
            Text("Open the Italian Game in Learn. After White develops the first knight, compare two ways to defend the e-pawn.")
            Text("In Play, use Recall to try the course line from memory. Then try Adapt against a new reply.")
        }
    }
}

private struct BoardSettings: View {
    @AppStorage("boardTheme") var theme = 0
    @AppStorage("letters") var letters = false
    @AppStorage("dots") var dots = true
    @AppStorage("coords") var coords = true
    @AppStorage("haptics") var haptics = true
    @AppStorage("sound") var sound = false
    @State private var reset = false
    var body: some View {
        Form {
            Diagram(fen:startFEN,flipped:false,selected:"e2",targets:["e3","e4"])
                .accessibilityElement(children:.ignore).accessibilityLabel("Board preview, white pawn selected on e2")
            Picker("Board",selection:$theme) {
                Text("Gallery").tag(0)
                Text("Slate").tag(3)
                Text("Sage").tag(1)
                Text("Walnut").tag(2)
            }.pickerStyle(.segmented)
            Toggle("Piece letters",isOn:$letters)
            Toggle("Coordinates",isOn:$coords)
            Toggle("Legal destinations",isOn:$dots)
            Toggle("Move sounds",isOn:$sound)
            Toggle("Haptics",isOn:$haptics)
            Button("Restore board defaults") { reset = true }
        }.scrollContentBackground(.hidden).background(Color.paper).navigationTitle("Board & pieces")
            .confirmationDialog("Restore board defaults?",isPresented:$reset,titleVisibility:.visible) {
                Button("Restore",role:.destructive) {
                    theme = 0
                    letters = false
                    dots = true
                    coords = true
                    haptics = true
                    sound = false
                }
            }
    }
}

private struct VoiceSettings: View {
    @AppStorage("coachSpeed") var speed = 0.47
    @Environment(\.accessibilityReduceMotion) var reduce
    @Environment(\.openURL) var openURL
    @Environment(\.scenePhase) var phase
    @State private var mic = ""
    @State private var speech = ""
    func refresh() {
        switch AVAudioApplication.shared.recordPermission {
        case .granted: mic = "Allowed"
        case .denied: mic = "Denied"
        default: mic = "Not requested"
        }
        switch SFSpeechRecognizer.authorizationStatus() {
        case .authorized: speech = "Allowed"
        case .denied: speech = "Denied"
        case .restricted: speech = "Restricted"
        default: speech = "Not requested"
        }
    }
    var body: some View {
        Form {
            Section("Spoken answers") {
                Picker("Speech rate",selection:$speed) {
                    Text("Slower").tag(0.38)
                    Text("Standard").tag(0.47)
                    Text("Faster").tag(0.55)
                }.pickerStyle(.segmented)
                Text("English (US) · Text remains visible during playback.")
            }
            Section("Dictation") {
                LabeledContent("Microphone",value:mic)
                LabeledContent("Speech recognition",value:speech)
                Text("Tap the microphone in Coach to request access. Dictation needs on-device recognition. You can always type a question.")
                Button("Open iPhone settings") {
                    if let url = URL(string:UIApplication.openSettingsURLString) { openURL(url) }
                }
            }
            Section("Accessibility") {
                LabeledContent("Reduce Motion",value:reduce ? "On" : "Off")
                Text("Change text size and motion in iPhone Accessibility settings. Select the start and end squares to move without dragging.")
            }
        }.onAppear { refresh() }
            .onChange(of:phase) { if phase == .active { refresh() } }
            .scrollContentBackground(.hidden).background(Color.paper).navigationTitle("Voice & access")
    }
}

struct ProfileSections: View {
    @EnvironmentObject var log: TrainingLog
    @AppStorage("playerName") var name = ""
    @AppStorage("playerRating") var rating = ""
    @AppStorage("playerSource") var source = ""
    var body: some View {
        Section {
            NavigationLink {
                Form { PlayerFields() }.scrollContentBackground(.hidden).background(Color.paper).navigationTitle("Player details")
            } label: {
                VStack(alignment:.leading,spacing:6) {
                    Text(name.isEmpty ? "Local profile" : name).font(.title2.weight(.semibold))
                    Text(rating.isEmpty ? "Rating unknown" : "\(rating) · \(source.isEmpty ? "Self-reported" : source)").foregroundStyle(.secondary)
                }.padding(.vertical,4)
            }
        }
        Section("Learning") {
            NavigationLink { MetricsView() } label: {
                Label("Practice history",systemImage:"chart.bar").badge(log.attempts.count)
            }
            NavigationLink { ReviewView() } label: {
                Label("Review queue",systemImage:"calendar").badge(log.dueCount)
            }
            NavigationLink("Your roadmap") { List { Roadmap() }.scrollContentBackground(.hidden).background(Color.paper).navigationTitle("Roadmap") }
        }
        Section("Preferences") {
            NavigationLink("Study & analysis") { Form { LearningFields() }.scrollContentBackground(.hidden).background(Color.paper).navigationTitle("Study & analysis") }
            NavigationLink("Board & pieces") { BoardSettings() }
            NavigationLink("Voice & accessibility") { VoiceSettings() }
        }
        Section {
            LabeledContent("Coach",value:"On device")
            LabeledContent("Paid requests",value:"Disabled · ₹0")
            Text("The coach uses local chess rules, course notes and Stockfish. This build has no cloud AI provider. Dictation processes speech on the device and saves no raw audio.").font(.footnote).foregroundStyle(.secondary)
        } header: { Text("Privacy & AI") }
    }
}

struct ProfileView: View {
    var body: some View { List { ProfileSections() }.scrollContentBackground(.hidden).background(Color.paper).navigationTitle("You") }
}

