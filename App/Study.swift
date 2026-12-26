import SwiftUI
import SQLite3
struct Node:Codable,Identifiable {
 var id=UUID()
 var fen:String
 var ply:Ply?
 var parent:Int?
 var children=[Int]()
 var preferred:Int?
 var note=""
 var label=""
 var saved=false
 var side=""
 var hidden=false
}
struct Study:Codable,Identifiable {
 var id=UUID()
 var title:String
 var nodes:[Node]
 var cursor=0, revision=0,panel=0
 var canonical=[Int]()
 var checkpoint:Int?
 var originalPanel=0
 var flipped=false
 var touched=Date()
 var originalPGN:String?
 var playerSide:String?
 var result="*"
 init(title:String,root:String){self.title=title;nodes=[Node(fen:root)]}
 var node:Node{nodes[cursor]}
 var path:[Int]{
 var ids=[Int](),i:Int?=cursor
 while let n=i {ids.append(n);i=nodes[n].parent}
 return ids.reversed()
 }
 var repetitions:Int {let key=keyOf(node.fen);return path.filter{keyOf(nodes[$0].fen)==key}.count}
 var next:Int?{
 if checkpoint==nil,let i=canonical.firstIndex(of:cursor),i+1<canonical.count{return canonical[i+1]}
 return node.preferred ?? node.children.first
 }
 mutating func jump(_ i:Int){
 if !canonical.isEmpty && !canonical.contains(i) && checkpoint==nil {checkpoint=cursor;originalPanel=panel}
 cursor=i
 }
 mutating func resume(){
 guard let i=checkpoint else{return}
 cursor=i;panel=originalPanel;checkpoint=nil
 }
 @discardableResult mutating func add(_ token:String)->Bool{
 guard let p=Position(fen:node.fen),let m=p.moves.first(where:{$0.san==token || $0.uci==token}),let after=p.play(token),repetitions<5 else{return false}
 let i:Int
 if let child=node.children.first(where:{nodes[$0].ply==m}){i=child}
 else {
 i=nodes.count
 nodes.append(Node(fen:after.fen,ply:m,parent:cursor))
 nodes[cursor].children.append(i)
 }
 nodes[cursor].preferred=i;jump(i);return true
 }
 var valid:Bool {
 guard nodes.indices.contains(cursor),nodes.first?.parent==nil,(0...3).contains(panel),(0...3).contains(originalPanel),
 canonical.allSatisfy({nodes.indices.contains($0)}),checkpoint.map({canonical.contains($0)}) ?? true else{return false}
 for (i,n) in nodes.enumerated(){
 guard Position(fen:n.fen) != nil,n.children.allSatisfy({$0>i && nodes.indices.contains($0) && nodes[$0].parent==i}),n.preferred.map({n.children.contains($0)}) ?? true else{return false}
 if i>0 {
 guard let k=n.parent,k>=0,k<i,nodes[k].children.contains(i),let m=n.ply,let p=Position(fen:nodes[k].fen),p.moves.contains(m),p.play(m.uci)?.fen==n.fen else{return false}
 }
 }
 return true
 }
}
@MainActor final class Library:ObservableObject {
 @Published var all=[Study]()
 @Published var active:UUID?
 @Published var error=""
 private var db:OpaquePointer?
 private var healthy=false
 init(){
 let fm=FileManager.default
 try? fm.createDirectory(at:.applicationSupportDirectory,withIntermediateDirectories:true)
 guard sqlite3_open(URL.applicationSupportDirectory.appending(path:"Outbook.sqlite").path,&db)==SQLITE_OK,
 exec("CREATE TABLE IF NOT EXISTS studies(id TEXT PRIMARY KEY,revision INTEGER,body BLOB);PRAGMA user_version=1") else{error="Local storage unavailable.";return}
 var q:OpaquePointer?
 defer{sqlite3_finalize(q)}
 guard sqlite3_prepare_v2(db,"SELECT body FROM studies",-1,&q,nil)==SQLITE_OK else{error="Cannot open studies.";return}
 while sqlite3_step(q)==SQLITE_ROW{
 guard let bytes=sqlite3_column_blob(q,0),let s=try? JSONDecoder().decode(Study.self,from:Data(bytes:bytes,count:Int(sqlite3_column_bytes(q,0)))) else{error="Could not decode a study. Existing data preserved.";return}
 all.append(s)
 }
 all.sort{$0.touched>$1.touched};healthy=true
 }
 func exec(_ sql:String)->Bool{sqlite3_exec(db,sql,nil,nil,nil)==SQLITE_OK}
 private func write(_ s:Study,replace:Bool=false)->Bool{
 var q:OpaquePointer?
 defer{sqlite3_finalize(q)}
 let sql="INSERT INTO studies VALUES (?,?,?) ON CONFLICT(id) DO UPDATE SET body=excluded.body,revision=excluded.revision WHERE studies.revision=excluded.revision-1"
 guard let data=try? JSONEncoder().encode(s),sqlite3_prepare_v2(db,sql,-1,&q,nil)==SQLITE_OK else{return false}
 let copy=unsafeBitCast(-1,to:sqlite3_destructor_type.self)
 sqlite3_bind_text(q,1,s.id.uuidString,-1,copy);sqlite3_bind_int64(q,2,Int64(s.revision))
 _=data.withUnsafeBytes{sqlite3_bind_blob(q,3,$0.baseAddress,Int32(data.count),copy)}
 return sqlite3_step(q)==SQLITE_DONE && sqlite3_changes(db)==1
 }
 func replace(_ studies:[Study])->Bool {
 guard healthy,exec("BEGIN IMMEDIATE"),exec("DELETE FROM studies"),studies.allSatisfy({write($0)}),exec("COMMIT") else{_=exec("ROLLBACK");error="Restore failed. Previous studies retained.";return false}
 all=studies;return true
 }
 func save(_ s:Study,show:Bool=true){
 var changed=s;changed.revision+=1;changed.touched=Date()
 guard healthy,write(changed) else{error="Could not save. Check available space and reopen the study.";return}
 all=[changed]+all.filter{$0.id != s.id}
 if show {active=s.id}
 }
 func open(_ title:String,_ line:String){
 var s=Study(title:title,root:startFEN)
 for t in line.split(separator:" "){if !s.add(String(t)){error="Cannot replay \(t) in \(title).";return}}
 if !line.isEmpty{s.canonical=s.path;s.cursor=0}
 if !line.isEmpty,let old=all.first(where:{$0.title==title && $0.canonical.count==s.canonical.count && $0.nodes.prefix(s.canonical.count).map(\.fen)==s.nodes.map(\.fen)}) {active=old.id;return}
 save(s)
 }
}

