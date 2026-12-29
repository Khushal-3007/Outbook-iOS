import SwiftUI

struct Folio: View {
    @Environment(\.colorScheme) private var scheme
    var body: some View {
        ZStack {
            Color.paper
            Image("Print9").resizable().scaledToFill().containerRelativeFrame([.horizontal,.vertical]).clipped().opacity(scheme == .dark ? 0.07 : 0.19)
            LinearGradient(colors:[.clear,Color.paper.opacity(0.96)],startPoint:.top,endPoint:.bottom)
        }.ignoresSafeArea().allowsHitTesting(false).accessibilityHidden(true)
    }
}
extension View {
    func folio() -> some View {
        scrollContentBackground(.hidden).background { Folio() }
            .listSectionSpacing(18).tint(Color.sage)
            .environment(\.defaultMinListRowHeight,50)
    }
}

struct Contents: View {
    @Binding var tab:Int
    @Namespace private var rule
    var body:some View {
        VStack(alignment:.leading,spacing:6) {
            Text("Outbook").font(.system(.largeTitle,design:.serif).bold())
            HStack(spacing:0) {
                ForEach(0..<5) { i in
                    if i != 0 { Spacer(minLength:2) }
                    Button { tab=i } label:{
                        Text(["Today","Learn","Lab","Play","You"][i])
                            .font(.body.weight(i == tab ? .semibold : .regular))
                            .lineLimit(1).minimumScaleFactor(0.65).frame(minWidth:44,minHeight:44)
                            .overlay(alignment:.bottom) {
                                if i == tab { Capsule().frame(height:2).matchedGeometryEffect(id:"tab",in:rule) }
                            }
                    }.accessibilityAddTraits(i == tab ? .isSelected : [])
                }
            }.overlay(alignment:.bottom){Divider()}
        }.buttonStyle(.plain).padding(.horizontal,24).padding(.top,8)
        .foregroundStyle(tab == 0 ? Color(red:0.24,green:0.065,blue:0.14) : Color.ink)
    }
}
extension Color {
    static let ink = Color(uiColor:UIColor { $0.userInterfaceStyle == .dark ? UIColor(red:1,green:0.92,blue:0.84,alpha:1) : UIColor(red:0.24,green:0.065,blue:0.14,alpha:1) })
}
struct Frontispiece:View {
    let title:String, caption:String, shot:Int
    @Environment(\.accessibilityReduceMotion) var reduced
    var body:some View {
        let reduce = reduced
        VStack(alignment:.leading,spacing:12) {
            Text(title).font(.system(size:37,weight:.regular,design:.serif)).tracking(-0.8)
                .minimumScaleFactor(0.72).lineLimit(3).accessibilityAddTraits(.isHeader)
            Text(caption).font(.subheadline.weight(.medium)).lineSpacing(2)
        }.frame(maxWidth:.infinity,alignment:.leading).padding(.leading,18)
        .padding(.trailing,12).containerRelativeFrame(.horizontal){w,_ in w * 0.47}
        .frame(maxWidth:.infinity,minHeight:192,alignment:.leading)
        .foregroundStyle(Color(red:0.24,green:0.065,blue:0.14))
        .background {
            GeometryReader { geo in
                Image("Print\(shot)").resizable().scaledToFill().offset(y:shot == 18 ? geo.size.width * 0.085 : 0)
                    .frame(width:geo.size.width,height:geo.size.height).clipped()
                    .overlay(LinearGradient(colors:[Color(red:1,green:0.94,blue:0.86),Color(red:1,green:0.94,blue:0.86).opacity(0.86),.clear],startPoint:.leading,endPoint:UnitPoint(x:0.63,y:0.5)))
            }
        }
        .clipShape(RoundedRectangle(cornerRadius:22))
        .overlay(RoundedRectangle(cornerRadius:22).stroke(Color.forest.opacity(0.13)))
        .visualEffect { effect, proxy in
            effect.scaleEffect(reduce ? 1 : 1 + min(0.055,max(0,proxy.frame(in:.scrollView).minY - 36)/1600),anchor:.bottom)
        }
        .listRowInsets(EdgeInsets()).listRowBackground(Color.clear).listRowSeparator(.hidden)
    }
}
struct Unroll:View {
    @Binding var text:String
    let hint:String
    @State private var open=false
    @FocusState private var focus:Bool
    var body:some View {
        HStack {
            Image(systemName:"magnifyingglass")
            if open || !text.isEmpty {
                TextField(hint,text:$text).focused($focus).autocorrectionDisabled()
                    .textInputAutocapitalization(.never).submitLabel(.search)
                    .transition(.opacity).onAppear{if open { focus=true }}
                Button { text=""; focus=false; open=false } label:{
                    Image(systemName:"xmark.circle.fill").frame(width:44,height:44)
                }.accessibilityLabel("Close search")
            } else {
                Button { open=true } label:{
                    Text(hint).lineLimit(1).minimumScaleFactor(0.8).frame(maxWidth:.infinity,minHeight:44,alignment:.leading)
                }
            }
        }.foregroundStyle(Color.ink).buttonStyle(.borderless).glide(open)
    }
}
struct PressSwitch:ToggleStyle {
    func makeBody(configuration:Configuration)->some View {
        Button { configuration.isOn.toggle() } label:{
            HStack {
                configuration.label.foregroundStyle(Color.ink)
                Spacer()
                Capsule().fill(configuration.isOn ? Color.forest : Color.secondary.opacity(0.38))
                    .frame(width:52,height:31)
                    .overlay(alignment:configuration.isOn ? .trailing : .leading){
                        Circle().fill(.white).frame(width:25,height:25).padding(3)
                    }.glide(configuration.isOn)
            }.frame(minHeight:44).contentShape(Rectangle())
        }.buttonStyle(PressStyle()).accessibilityRepresentation {
            Toggle(isOn:Binding(get:{configuration.isOn},set:{configuration.isOn=$0})){configuration.label}.toggleStyle(.switch)
        }
    }
    struct PressStyle:ButtonStyle {
        @Environment(\.accessibilityReduceMotion) var reduced
        func makeBody(configuration:Configuration)->some View {
            configuration.label.scaleEffect(x:1,y:configuration.isPressed && !reduced ? 0.91 : 1).glide(configuration.isPressed)
        }
    }
}
struct RoyalTile:View {
    @GestureState private var offset:CGFloat=0
    @Environment(\.accessibilityReduceMotion) var reduced
    var body:some View {
        HStack {
            VStack(alignment:.leading) {
                Text("Outbook").font(.system(.title2,design:.serif))
                Text("Version " + (Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "–")).font(.subheadline)
            }
            Spacer()
            if let king=chessSprites["lightk"] {
                Image(uiImage:king).resizable().scaledToFit().frame(width:48,height:48).padding(6)
                    .background(Color.forest,in:RoundedRectangle(cornerRadius:16))
                    .rotationEffect(.degrees(reduced ? 0 : Double(offset)/6)).offset(x:offset)
                    .gesture(DragGesture(minimumDistance:8).updating($offset){value,state,_ in state=min(10,max(-76,value.translation.width))})
                    .animation(reduced ? nil : .spring(duration:0.34,bounce:0.28),value:offset == 0)
                    .accessibilityHidden(true)
            }
        }.padding(.vertical,8)
    }
}
