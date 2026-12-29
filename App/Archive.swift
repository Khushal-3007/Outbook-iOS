import SwiftUI
import CryptoKit
import UniformTypeIdentifiers

private struct StudyFile: Codable {
 let version:Int
 let data:Data
 let digest:Data
}
struct ArchiveView:View {
 @EnvironmentObject var library:Library
 @State private var url:URL?
 @State private var picking=false
 @State private var pending:[Study]?
 @State private var status=""
 var body:some View {
 Form{
 Section("Study backup"){
 Text("Includes boards, moves, notes and repertoire. Practice results, conversations and preferences stay on this device.")
 Button("Prepare backup"){
 do{
 let data=try JSONEncoder().encode(library.all)
 let file=StudyFile(version:1,data:data,digest:Data(SHA256.hash(data:data)))
 let target=FileManager.default.temporaryDirectory.appending(path:"Outbook-\(UUID()).json")
 try JSONEncoder().encode(file).write(to:target,options:[.atomic,.completeFileProtection]);url=target
 }catch{status="Could not write backup. Check device storage."}
 }
 if let url{ShareLink("Save or share backup",item:url)}
 Button("Open backup"){picking=true}
 if !status.isEmpty{Text(status)}
 }
 }.scrollContentBackground(.hidden).background(Color.paper).navigationTitle("Study backup")
 .fileImporter(isPresented:$picking,allowedContentTypes:[.json]){result in
 do{
 let target=try result.get()
 let scoped=target.startAccessingSecurityScopedResource()
 defer{if scoped{target.stopAccessingSecurityScopedResource()}}
 guard (try target.resourceValues(forKeys:[.fileSizeKey]).fileSize ?? Int.max)<50_000_000 else{status="Backup exceeds 50 MB.";return}
 let file=try JSONDecoder().decode(StudyFile.self,from:Data(contentsOf:target))
 guard file.version==1,file.digest==Data(SHA256.hash(data:file.data)) else{status="Incorrect version or checksum.";return}
 let studies=try JSONDecoder().decode([Study].self,from:file.data)
 guard studies.allSatisfy({$0.valid && $0.revision>=0 && $0.revision<Int.max-1}),Set(studies.map(\.id)).count==studies.count else{status="Invalid study data.";return}
 pending=studies
 }catch{status="Could not read this backup."}
 }
 .confirmationDialog("Replace all studies with \(pending?.count ?? 0) from backup?",isPresented:Binding(get:{pending != nil},set:{if !$0{pending=nil}}),titleVisibility:.visible){
 Button("Replace studies",role:.destructive){if let pending,library.replace(pending){status="Restored \(pending.count) studies."}}
 }
 }
}
