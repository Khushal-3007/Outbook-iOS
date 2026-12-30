import Foundation
import SQLite3
let startFEN = "rnbqkbnr/pppppppp/8/8/8/8/PPPPPPPP/RNBQKBNR w KQkq - 0 1"
struct Ply:Codable,Hashable,Sendable {
 let uci:String
 let san:String
}
func squares(_ fen:String)->[Character] {
 var a=[Character]()
 for c in fen.prefix(while:{$0 != " "}) where c != "/" {
 if let n=c.wholeNumberValue,n<=8 {a += Array(repeating:".",count:n)} else {a.append(c)}
 }
 return a
}
func squareName(_ i:Int)->String { String(Array("abcdefgh")[i%8])+String(8-i/8) }
func keyOf(_ fen:String)->String {fen.split(separator:" ").prefix(4).joined(separator:" ")}
struct Position:Sendable {
 let fen:String
 let state:String
 let moves:[Ply]
 var white:Bool {fen.contains(" w ")}
 var terminal:Bool { !state.isEmpty && state != "Check" }
 init?(fen:String,move:String = ""){
 guard fen.utf8.count<160,fen.range(of:#"^[prnbqkPRNBQK1-8/]+ [wb] (-|K?Q?k?q?) (-|[a-h][36]) [0-9]+ [1-9][0-9]*$"#,options:.regularExpression) != nil else{return nil}
 let f=fen.components(separatedBy:" "),a=squares(fen)
 guard f.count==6,!f[2].isEmpty,a.count==64,(Int(f[4]) ?? 999)<=255,(Int(f[5]) ?? 99999)<=16384,
 f[0].split(separator:"/").count==8, f[0].split(separator:"/").allSatisfy({squares(String($0)).count==8}),
 !a.prefix(8).contains(where:{$0.lowercased()=="p"}),!a.suffix(8).contains(where:{$0.lowercased()=="p"}) else{return nil}
 for light in [true,false] {
 let army=a.filter{$0 != "." && $0.isUppercase==light}
 func count(_ p:Character)->Int {army.filter{$0.lowercased()==String(p)}.count}
 guard count("k")==1,army.count<=16,count("p")<=8,count("p")+max(0,count("q")-1)+["r","n","b"].reduce(0,{$0+max(0,count(Character($1))-2)})<=8 else{return nil}
 }
 for (flag,k,r) in [("K",60,63),("Q",60,56),("k",4,7),("q",4,0)] where f[2].contains(flag) {
 guard a[k]==(k==60 ? "K":"k"),a[r]==(k==60 ? "R":"r") else{return nil}
 }
 if f[3] != "-" {
 let w=f[1]=="w"
 guard let i=(0..<64).first(where:{squareName($0)==f[3]}),i/8==(w ? 2:5),a[i]==".",a[i+(w ? 8 : -8)]==(w ? "p":"P"),a[i+(w ? -8 : 8)]==".",Int(f[4])==0 else{return nil}
 }
 let parts=String(cString:ob_moves(fen,move)).components(separatedBy:"|")
 guard parts.count>=2 else{return nil}
 self.fen=parts[0];state=parts[1]
 moves=parts.dropFirst(2).compactMap{let bits=$0.components(separatedBy:":");return bits.count==2 ? Ply(uci:bits[0],san:bits[1]):nil}
 }
 func play(_ token:String)->Position? {
 guard !terminal,let m=moves.first(where:{$0.uci==token || $0.san==token}) else{return nil}
 return Position(fen:fen,move:m.uci)
 }
}
struct Candidate:Sendable {
 let uci:[String],san:[String],score:String,depth:Int
 let cp:Int?
}
// Final and provisional output use identical legality and sign checks.
private func candidates(_ raw:String,at p:Position,leadingOnly:Bool=false)->[Candidate] {
 var found=[Int:Candidate]()
 for row in raw.components(separatedBy:"\n").reversed() where !row.contains("bound") {
 let t=row.components(separatedBy:" ")
 func value(_ key:String)->Int? {guard let i=t.firstIndex(of:key),i+1<t.count else{return nil};return Int(t[i+1])}
 guard let k=value("multipv"),(!leadingOnly || k==1),found[k]==nil,let d=value("depth"),let score=value("cp") ?? value("mate"),let index=t.firstIndex(of:"pv") else{continue}
 let line=Array(t.dropFirst(index+1).filter{!$0.isEmpty})
 var cur=p,san=[String]()
 for m in line {guard let ply=cur.moves.first(where:{$0.uci==m}),let next=cur.play(m) else{break};san.append(ply.san);cur=next}
 guard !san.isEmpty,san.count==line.count else{continue}
 let n=score*(p.white ? 1 : -1),mate=t.contains("mate")
 found[k]=Candidate(uci:line,san:san,score:mate ? "M\(n)" : String(format:"%+.2f",Double(n)/100),depth:d,cp:mate ? nil:n)
 }
 return found.keys.sorted().compactMap{found[$0]}
 }

private final class SearchFeed:Sendable {
 let position:Position
 let publish:@MainActor @Sendable (Candidate)->Void
 init(_ p:Position,_ publish:@escaping @MainActor @Sendable (Candidate)->Void) {
    position=p;self.publish=publish
 }
 func receive(_ info:String) {
    guard let lead=candidates(info,at:position,leadingOnly:true).first else{return}
    Task { @MainActor [publish] in publish(lead) }
 }
}

actor Searcher {
 static let shared=Searcher()
 private var cache=[String:[Candidate]]()
 private var order=[String]()
 func run(root:String,path:[String],at p:Position,preset:Int) async ->[Candidate] {
    await run(root:root,path:path,at:p,preset:preset,progress:nil)
 }
 func run(root:String,path:[String],at p:Position,preset:Int,
          progress:(@MainActor @Sendable (Candidate)->Void)?) async ->[Candidate] {
    let request=UUID().uuidString
    return await withTaskCancellationHandler(operation:{
        search(root:root,path:path,at:p,preset:preset,request:request,progress:progress)
    },onCancel:{
        ob_cancel_search(request)
    })
 }
 // Never suspend between starting Stockfish and copying its shared output.
 private func search(root:String,path:[String],at p:Position,preset:Int,request:String,
                     progress:(@MainActor @Sendable (Candidate)->Void)?)->[Candidate] {
    let info=ProcessInfo.processInfo
    guard !Task.isCancelled,!p.terminal,info.thermalState != .critical,let net=Bundle.main.path(forResource:"engine",ofType:"nnue") else{return []}
    let level=info.isLowPowerModeEnabled || info.thermalState == .serious ? 0 : min(2,max(0,preset))
    let cmd="fen \(root) moves "+path.joined(separator:" ")
    // Identical boards can have different repetition histories.
    let key="\(level)|\(p.fen)|\(cmd)"
    if let hit=cache[key] {return hit}
    let ms=Int32([750,3200,15000][level])
    let depth=Int32([12,18,25][level])
    let raw:String
    if let progress {
        let feed=SearchFeed(p,progress)
        raw=withExtendedLifetime(feed) {
            String(cString:ob_engine_stream(net,cmd,ms,depth,request,{ context,row in
                guard let context,let row else{return}
                Unmanaged<SearchFeed>.fromOpaque(context).takeUnretainedValue().receive(String(cString:row))
            },Unmanaged.passUnretained(feed).toOpaque()))
        }
    }else{
        raw=String(cString:ob_engine_stream(net,cmd,ms,depth,request,nil,nil))
    }
    guard !Task.isCancelled else{return []}
    let final=candidates(raw,at:p)
    guard !Task.isCancelled,!final.isEmpty else{return []}
    if order.count>=96 {cache.removeValue(forKey:order.removeFirst())}
    order.append(key);cache[key]=final
    return final
 }
}
func openingName(_ path:[Node])->String {
 guard let url=Bundle.main.url(forResource:"openings",withExtension:"sqlite") else{return "Catalog unavailable"}
 var db:OpaquePointer?,s:OpaquePointer?
 defer{sqlite3_finalize(s);sqlite3_close(db)}
 guard sqlite3_open_v2(url.path,&db,SQLITE_OPEN_READONLY,nil)==SQLITE_OK,sqlite3_prepare_v2(db,"SELECT eco,name,uci FROM book WHERE position=?",-1,&s,nil)==SQLITE_OK else{return "Catalog unavailable"}
 for (j,n) in path.reversed().enumerated(){
 sqlite3_reset(s);sqlite3_bind_text(s,1,keyOf(n.fen),-1,unsafeBitCast(-1,to:sqlite3_destructor_type.self))
 if sqlite3_step(s)==SQLITE_ROW {
 func col(_ i:Int32)->String{String(cString:sqlite3_column_text(s,i))}
 let kind=j>0 ? "Last known" : path.compactMap{$0.ply?.uci}.joined(separator:" ")==col(2) ? "Exact":"Position match"
 return "\(kind) · \(col(0))  \(col(1))"
 }
 }
 return path.count==1 ? "Initial study position":"Outside the opening catalog"
}
