import SwiftUI
import AudioToolbox
extension Color {
 static let ink = Color(red:0.24,green:0.065,blue:0.14)
 static let paper = Color(red:1,green:0.96,blue:0.91)
 static let sage = Color(red:0.36,green:0.09,blue:0.21)
 static let forest = Color.ink
 static let captionInk = Color(red:0.39,green:0.29,blue:0.28)
}
func pieceName(_ c:Character)->String {
 let names=["p":"pawn","b":"bishop","n":"knight","k":"king","q":"queen","r":"rook"]
 return c=="." ? "empty":(c.isUppercase ? "White ":"Black ")+(names[c.lowercased()] ?? "")
}
extension View {
 func glide<V:Equatable>(_ value:V)->some View {modifier(Glide(value:value))}
 func boardFinish()->some View {clipShape(RoundedRectangle(cornerRadius:10)).overlay(RoundedRectangle(cornerRadius:10).stroke(Color.sage.opacity(0.26)).allowsHitTesting(false)).shadow(color:Color.forest.opacity(0.18),radius:12,y:6)}
}
private struct Glide<V:Equatable>:ViewModifier {
 let value:V
 @Environment(\.accessibilityReduceMotion) var reduce
 func body(content:Content)->some View {content.animation(reduce ? nil:.smooth(duration:0.26),value:value)}
}
struct Diagram:View {
 @Environment(\.accessibilityReduceMotion) private var reduce
 @GestureState private var tracking:DragGesture.Value?
 @State private var origin=[Int:Int]()
 private func glidePieces(_ old:String,_ new:String){
 guard !reduce else{return}
 let before=squares(old),after=squares(new)
 guard before.count==64,after.count==64 else{return}
 let changed=(0..<64).filter{before[$0] != after[$0]}
 guard changed.count<=4 else{return}
 var delta=[Int:Int]()
 for dest in changed where after[dest] != "."{
 if let src=changed.first(where:{before[$0]==after[dest] && after[$0]=="."}){delta[dest]=src}
 }
 origin=delta
 DispatchQueue.main.async{withAnimation(.easeOut(duration:0.21)){origin=[:]}}
 }

 let fen:String
 let flipped:Bool
 var selected:String?=nil
 var targets:[String]=[]
 var last:String=""
 var tap:((String)->Void)?=nil
 var drag:((String,String)->Void)?=nil
 @AppStorage("coords") var coords=true
 @AppStorage("dots") var dots=true
 @AppStorage("boardTheme") var theme=1
 @AppStorage("letters") var letters=false
 var body:some View{
 let a=squares(fen)
 GeometryReader{ geo in
 let side=min(geo.size.width,geo.size.height)/8
 let start=tracking?.startLocation ?? CGPoint(x:-1,y:-1)
 let from=Int(start.y/max(side,1))*8+Int(start.x/max(side,1))
 let moving=tracking != nil && drag != nil && start.x>=0 && start.y>=0 && start.x<8*side && start.y<8*side
 ZStack(alignment:.topLeading){
 ForEach(0..<64,id:\.self){j in
 let i=flipped ? 63-j:j
 let name=squareName(i)
 let c=a.count==64 ? a[i]:Character(".")
 let dark=(i/8+i%8)%2==1
 let base=theme==0 ? Color(red:0.55,green:0.34,blue:0.36) : theme==3 ? Color(red:0.48,green:0.58,blue:0.70) : theme==1 ? Color(red:0.39,green:0.54,blue:0.32):Color.brown
 ZStack{
 dark ? base:Color(red:0.98,green:0.92,blue:0.81)
 if last.contains(name){ Color.yellow.opacity(0.46) }
 if selected==name {Rectangle().strokeBorder(.yellow,lineWidth:3)}
 if c != "." {
 Group{
 if !letters,let sprite=chessSprites[(c.isUppercase ? "light":"dark")+c.lowercased()] {
 Image(uiImage:sprite).renderingMode(.original).resizable().frame(width:side*0.93,height:side*0.93)
 } else {Text(c.uppercased()).font(.system(size:side*0.55,weight:.heavy)).foregroundStyle(c.isUppercase ? .white:.black).shadow(radius:1)}
 }
 .offset(x:CGFloat((origin[i] ?? i)%8-i%8)*side*(flipped ? -1:1),y:CGFloat((origin[i] ?? i)/8-i/8)*side*(flipped ? -1:1))
 .scaleEffect(moving && j==from ? 1.15 : selected==name ? 1.08:1)
 .offset(moving && j==from ? tracking?.translation ?? .zero : .zero)
 }
 if dots && targets.contains(name) {
 if c=="." {Circle().fill(.black.opacity(0.27)).padding(side*0.35)}
 else {Circle().strokeBorder(.black.opacity(0.32),lineWidth:side*0.10)}
 }
 if coords && side>26 {
 if j%8==0 {Text(String(name.suffix(1))).frame(maxWidth:.infinity,maxHeight:.infinity,alignment:.topLeading).padding(1)}
 if j/8==7 {Text(String(name.prefix(1))).frame(maxWidth:.infinity,maxHeight:.infinity,alignment:.bottomTrailing).padding(1)}
 }
 }.font(.system(size:side*0.2,weight:.bold)).foregroundStyle(dark ? .white:.black)
 .frame(width:side,height:side).contentShape(Rectangle())
 .accessibilityElement(children:.ignore).accessibilityLabel("\(name), \(pieceName(c))\(targets.contains(name) ? ", legal destination":"")")
 .accessibilityAction{tap?(name)}
 .zIndex(moving && j==from ? 3 : origin[i] == nil ? 0:1)
 .offset(x:CGFloat(j%8)*side,y:CGFloat(j/8)*side)
 }
 }.frame(width:side*8,height:side*8,alignment:.topLeading)
 .contentShape(Rectangle()).gesture(DragGesture(minimumDistance:0).updating($tracking){value,state,_ in if abs(value.translation.width)+abs(value.translation.height)>5 {state=value} }.onEnded{v in
 func index(_ pt:CGPoint)->String? {
 guard pt.x>=0,pt.y>=0,pt.x<side*8,pt.y<side*8 else{return nil}
 let i=Int(pt.x/side)+8*Int(pt.y/side)
 return squareName(flipped ? 63-i:i)
 }
 guard let a=index(v.startLocation),let b=index(v.location) else{return}
 if a==b {tap?(a)} else {drag?(a,b)}
 },including:tap==nil ? .none:.all)
 }.aspectRatio(1,contentMode:.fit).clipShape(RoundedRectangle(cornerRadius:10))
 .onChange(of:fen){old,new in glidePieces(old,new)}
 .glide(selected).glide(flipped).glide(theme)
 }
}
struct InteractiveBoard:View{
 let position:Position
 let flipped:Bool
 var last:String=""
 let play:(String)->Void
 @State private var selected:String?
 @State private var choices=[Ply]()
 @State private var warning=""
 @AppStorage("haptics") var haptics=true
 @AppStorage("sound") var sound=false
 func commit(_ move:String){
 selected=nil;warning=""
 if haptics {UIImpactFeedbackGenerator(style:.light).impactOccurred()}
 if sound{AudioServicesPlaySystemSound(1104)}
 play(move)
 }
 func select(_ name:String){
 warning=""
 if selected==name{selected=nil;return}
 if position.moves.contains(where:{$0.uci.hasPrefix(name)}){selected=name;return}
 guard let from=selected else{warning="Start with a movable \(position.white ? "white":"black") piece.";return}
 let m=position.moves.filter{$0.uci.hasPrefix(from+name)}
 if m.count>1{choices=m}
 else if let first=m.first{commit(first.uci)}
 else {warning="\(from) to \(name) is unavailable. Choose a highlighted square."}
 }
 var body:some View{
 VStack(spacing:4){
 Diagram(fen:position.fen,flipped:flipped,selected:selected,targets:position.moves.filter{$0.uci.hasPrefix(selected ?? "!")}.map{String($0.uci.dropFirst(2).prefix(2))},last:last,tap:select,drag:{a,b in
 selected=nil;select(a);if selected != nil {select(b)}
 })
 .overlay(alignment:.top){if !warning.isEmpty{Text(warning).font(.subheadline).padding(8).background(Color.paper,in:RoundedRectangle(cornerRadius:10)).allowsHitTesting(false)}}
 }.onChange(of:position.fen){selected=nil;choices=[];warning=""}
 .confirmationDialog("Promote to",isPresented:Binding(get:{!choices.isEmpty},set:{if !$0{choices=[]}})){
 ForEach(choices,id:\.self){m in Button(m.san){commit(m.uci)}}
 }
 }
}
let chessSprites:[String:UIImage] = {
 var result=[String:UIImage]()
 for side in ["light","dark"] {
 for piece in "pnbrqk" {
 let key=side+String(piece)
 if let path=Bundle.main.path(forResource:key,ofType:"png"),let image=UIImage(contentsOfFile:path){result[key]=image}
 }
 }
 return result
}()
