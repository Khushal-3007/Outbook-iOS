import SwiftUI
import AudioToolbox
extension Color {
 static let forest=Color(red:0.07,green:0.29,blue:0.24)
 static let sage=Color(uiColor:UIColor { $0.userInterfaceStyle == .dark ? UIColor(red:0.53,green:0.86,blue:0.72,alpha:1) : UIColor(red:0.06,green:0.35,blue:0.28,alpha:1) })
 static let paper=Color(uiColor:UIColor { $0.userInterfaceStyle == .dark ? UIColor(red:0.065,green:0.07,blue:0.06,alpha:1) : UIColor(red:0.97,green:0.965,blue:0.94,alpha:1) })
}
func pieceName(_ c:Character)->String {
 let names=["p":"pawn","b":"bishop","n":"knight","k":"king","q":"queen","r":"rook"]
 return c=="." ? "empty":(c.isUppercase ? "White ":"Black ")+(names[c.lowercased()] ?? "")
}
struct Diagram:View {
 let fen:String
 let flipped:Bool
 var selected:String?=nil
 var targets:[String]=[]
 var last:String=""
 var tap:((String)->Void)?=nil
 var drag:((String,String)->Void)?=nil
 @AppStorage("coords") var coords=true
 @AppStorage("dots") var dots=true
 @AppStorage("boardTheme") var theme=0
 @AppStorage("letters") var letters=false
 var body:some View{
 let a=squares(fen)
 GeometryReader{ geo in
 let side=min(geo.size.width,geo.size.height)/8
 ZStack(alignment:.topLeading){
 ForEach(0..<64,id:\.self){j in
 let i=flipped ? 63-j:j
 let name=squareName(i)
 let c=a.count==64 ? a[i]:Character(".")
 let dark=(i/8+i%8)%2==1
 let base=theme==0 ? Color(red:0.38,green:0.56,blue:0.49) : theme==1 ? Color(red:0.39,green:0.49,blue:0.56):Color.brown
 ZStack{
 dark ? base:Color(red:0.94,green:0.92,blue:0.84)
 if last.contains(name){ Color.yellow.opacity(0.48) }
 if selected==name {Rectangle().strokeBorder(.yellow,lineWidth:3)}
 if c != "." {
 if !letters,let sprite=chessSprites[(c.isUppercase ? "light":"dark")+c.lowercased()] {
 Image(uiImage:sprite).renderingMode(.original).resizable().frame(width:side*0.91,height:side*0.91)
 } else {Text(c.uppercased()).font(.system(size:side*0.55,weight:.heavy)).foregroundStyle(c.isUppercase ? .white:.black).shadow(radius:1)}
 
 }
 if dots && targets.contains(name) {
 if c=="." {Circle().fill(.black.opacity(0.27)).padding(side*0.35)}
 else {Circle().strokeBorder(.orange,lineWidth:3)}
 }
 if coords && side>26 {
 if j%8==0 {Text(String(name.suffix(1))).frame(maxWidth:.infinity,maxHeight:.infinity,alignment:.topLeading).padding(1)}
 if j/8==7 {Text(String(name.prefix(1))).frame(maxWidth:.infinity,maxHeight:.infinity,alignment:.bottomTrailing).padding(1)}
 }
 }.font(.system(size:side*0.2,weight:.bold)).foregroundStyle(dark ? .white:.black)
 .frame(width:side,height:side).contentShape(Rectangle())
 .accessibilityElement(children:.ignore).accessibilityLabel("\(name), \(pieceName(c))\(targets.contains(name) ? ", legal destination":"")")
 .accessibilityAction{tap?(name)}
 .offset(x:CGFloat(j%8)*side,y:CGFloat(j/8)*side)
 }
 }.frame(width:side*8,height:side*8,alignment:.topLeading)
 .contentShape(Rectangle()).gesture(DragGesture(minimumDistance:0).onEnded{v in
 func index(_ pt:CGPoint)->String? {
 guard pt.x>=0,pt.y>=0,pt.x<side*8,pt.y<side*8 else{return nil}
 let i=Int(pt.x/side)+8*Int(pt.y/side)
 return squareName(flipped ? 63-i:i)
 }
 guard let a=index(v.startLocation),let b=index(v.location) else{return}
 if a==b {tap?(a)} else {drag?(a,b)}
 },including:tap==nil ? .none:.all)
 }.aspectRatio(1,contentMode:.fit).clipShape(RoundedRectangle(cornerRadius:12))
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
 if !warning.isEmpty{Text(warning).font(.caption).foregroundStyle(.secondary)}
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
