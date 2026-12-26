#if os(macOS)
import XCTest
import ImageIO
import CryptoKit
@testable import NetworkMedia

/// A real loopback HTTP peer, with no NAS/account dependency and no remote writes.
final class TransportIntegrationTests: XCTestCase {
    private var process: Process!
    private var directory: URL!
    private var port = 0
    override func setUp() async throws {
        directory = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        process = Process(); process.executableURL = URL(fileURLWithPath: "/usr/bin/python3")
        process.arguments = ["-u", "-c", #"""
import http.server,sys,pathlib,time,json,urllib.parse,hashlib,xml.sax.saxutils
root=pathlib.Path(sys.argv[1])
class Handler(http.server.BaseHTTPRequestHandler):
 def log_message(self,*args): pass
 def artwork_status(self):
  forced=root/'artwork-status'
  if forced.exists(): return int(forced.read_text())
  return 200 if self.headers.get('Authorization')=='Basic dGVzdDp0ZXN0' else 401
 def artwork_reply(self,status):
  with (root/'artwork-events').open('a') as f:
   f.write(self.command+' '+str(status)+' '+hashlib.sha256(self.path.encode()).hexdigest()[:16]+'\n')
  self.send_response(status)
  if status==401:self.send_header('WWW-Authenticate','Basic realm="artwork-fixture"')
  self.end_headers()
 def artwork_path(self):
  return root/'artwork-tree'/urllib.parse.unquote(self.path.removeprefix('/artwork-tree/'))
 def artwork_etag(self,path):
  return '"'+hashlib.sha256(path.read_bytes()).hexdigest()+'"'
 def do_POST(self):
  p=urllib.parse.parse_qs(self.rfile.read(int(self.headers.get('Content-Length','0'))).decode())
  with (root/'requests').open('a') as f:f.write(self.command+' '+self.path+' '+p.get('method',[''])[0]+'\n')
  if self.path.startswith('/redirect/'):
   self.send_response(307);self.send_header('Location','/forbidden/');self.end_headers();return
  self.send_response(200);self.end_headers()
  try:
   if self.path.startswith('/slow/'):time.sleep(2)
   if self.path.startswith('/large/'):
    for _ in range(80):self.wfile.write(b'x'*65536)
    return
   if p['method']==['query']:data={p['query'][0]:{'path':'entry.cgi','minVersion':1,'maxVersion':2}}
   else:
    assert p['_sid']==['private+sid&body']
    data={'shares':[{'path':'/video','isdir':True}],'total':1}
   self.wfile.write(json.dumps({'success':True,'data':data}).encode())
  except (BrokenPipeError,ConnectionResetError):pass
 def do_GET(self):
  if self.path.startswith('/artwork-tree/'):
   status=self.artwork_status(); path=self.artwork_path()
   if status==200 and (not path.is_file() or path.suffix.lower()!='.png'): status=404
   if status==200 and self.headers.get('If-Match')!=self.artwork_etag(path): status=412
   self.artwork_reply(status)
   if status==200:self.wfile.write(path.read_bytes())
   return
  with (root/'requests').open('a') as f: f.write(self.command+' '+self.path+' -\n')
  if self.path.startswith('/public-'):
   with (root/'public-headers').open('a') as f:f.write(json.dumps({'authorization':self.headers.get('Authorization')is not None,'cookie':self.headers.get('Cookie')is not None,'method':self.command})+'\n')
   if self.path.startswith('/public-auth/'):
    self.send_response(401);self.send_header('WWW-Authenticate','Basic realm="public-probe"');self.end_headers();return
   if self.path.startswith('/public-redirect/'):
    self.send_response(302);self.send_header('Location','/forbidden/');self.end_headers();return
   self.send_response(200);self.end_headers()
   try:
    if self.path.startswith('/public-slow/'):time.sleep(2)
    if self.path.startswith('/public-large/'):
     for _ in range(20):self.wfile.write(b'x'*65536)
    elif self.path.startswith('/public-plex/'):self.wfile.write(b'<MediaContainer machineIdentifier="owned-plex" version="1.40"/>')
    elif self.path.startswith('/public-music/'):self.wfile.write(json.dumps({'subsonic-response':{'status':'failed','version':'1.16.1','type':'navidrome','error':{'code':10}}}).encode())
    elif self.path.startswith('/public-html/'):self.wfile.write(b'<html>sign in</html>')
    else:self.wfile.write(json.dumps({'ProductName':'Emby Server'if self.path.startswith('/public-emby/')else'Jellyfin Server','Id':'owned-server','Version':'1.0'}).encode())
   except (BrokenPipeError,ConnectionResetError):pass
   return
  if self.path.endswith('.jpg'):
   with (root/'image-requests').open('a') as f:f.write(self.command+' '+self.path+' '+str(self.headers.get('If-Match'))+'\n')
   if self.path=='/auth.jpg' and self.headers.get('Authorization')!='Basic dGVzdDp0ZXN0':
    self.send_response(401);self.send_header('WWW-Authenticate','Basic realm="fixture"');self.end_headers();return
   if self.path=='/redirect.jpg':
    self.send_response(302);self.send_header('Location','/forbidden.jpg');self.end_headers();return
   if self.path=='/denied.jpg':self.send_response(403);self.end_headers();return
   self.send_response(200)
   if self.path=='/large-header.jpg':self.send_header('Content-Length',str(9*1024*1024))
   self.end_headers()
   try:
    if self.path=='/slow.jpg':time.sleep(2)
    if self.path.startswith('/large-'):
     for _ in range(132):self.wfile.write(b'x'*65536)
    else:self.wfile.write(b'image-fixture')
   except (BrokenPipeError,ConnectionResetError):pass
   return
  if self.path=='/auth.nfo' and self.headers.get('Authorization')!='Basic dGVzdDp0ZXN0':
   self.send_response(401);self.send_header('WWW-Authenticate','Basic realm="fixture"');self.end_headers();return
  if self.path=='/redirect.nfo':
   self.send_response(302);self.send_header('Location','http://127.0.0.1:'+str(self.server.server_port)+'/forbidden.nfo');self.end_headers();return
  if self.path=='/denied.nfo':self.send_response(403);self.end_headers();return
  self.send_response(200)
  if self.path=='/large-header.nfo':
   self.send_header('Content-Length',str(600*1024));self.end_headers()
   try:self.wfile.write(b'x'*(600*1024))
   except (BrokenPipeError,ConnectionResetError):pass
   return
  self.end_headers()
  try:
   if self.path=='/slow.nfo':time.sleep(2)
   if self.path=='/large-stream.nfo':
    for _ in range(12):self.wfile.write(b'x'*65536)
   else:self.wfile.write(b'<movie><title>Fixture title</title><thumb>http://external.invalid/p.jpg</thumb></movie>')
  except (BrokenPipeError,ConnectionResetError):pass
 def do_PROPFIND(self):
  if self.path.startswith('/artwork-tree/'):
   status=self.artwork_status(); path=self.artwork_path()
   if status==200 and (not path.is_dir() or self.headers.get('Depth')!='1'): status=404
   self.artwork_reply(207 if status==200 else status)
   if status!=200:return
   responses=[]
   for item in [path,*sorted(path.iterdir())]:
    href='/artwork-tree/'+urllib.parse.quote(item.relative_to(root/'artwork-tree').as_posix())
    if item==root/'artwork-tree':href='/artwork-tree'
    if item.is_dir():
     href+='/'; props='<d:resourcetype><d:collection/></d:resourcetype>'
    else:
     props=f'<d:resourcetype/><d:getcontentlength>{item.stat().st_size}</d:getcontentlength><d:getetag>{self.artwork_etag(item)}</d:getetag>'
    responses.append(f'<d:response><d:href>{xml.sax.saxutils.escape(href)}</d:href><d:propstat><d:prop>{props}</d:prop><d:status>HTTP/1.1 200 OK</d:status></d:propstat></d:response>')
   self.wfile.write(('<d:multistatus xmlns:d="DAV:">'+''.join(responses)+'</d:multistatus>').encode())
   return
  with (root/'requests').open('a') as f: f.write(self.command+' '+self.path+' '+str(self.headers.get('Depth'))+'\n')
  if self.path=='/auth/' and self.headers.get('Authorization')!='Basic dGVzdDp0ZXN0':
   self.send_response(401);self.send_header('WWW-Authenticate','Basic realm="fixture"');self.end_headers();return
  if self.path=='/redirect/':
   self.send_response(302);self.send_header('Location','/forbidden/');self.end_headers();return
  if self.path=='/denied/': self.send_response(403);self.end_headers();return
  self.send_response(207)
  if self.path=='/large-header/': self.send_header('Content-Length',str(5*1024*1024));self.end_headers();return
  self.end_headers()
  try:
   if self.path=='/slow/': time.sleep(2)
   if self.path=='/large-stream/':
    for _ in range(80): self.wfile.write(b'x'*65536)
   else:
    body='<d:multistatus xmlns:d="DAV:"><d:response><d:href>'+self.path+'</d:href><d:propstat><d:prop><d:resourcetype><d:collection/></d:resourcetype></d:prop><d:status>HTTP/1.1 200 OK</d:status></d:propstat></d:response></d:multistatus>'
    self.wfile.write(body.encode())
  except (BrokenPipeError,ConnectionResetError): pass
server=http.server.ThreadingHTTPServer(('127.0.0.1',0),Handler)
(root/'port').write_text(str(server.server_port))
server.serve_forever()
"""#, directory.path]
        process.standardOutput = FileHandle.nullDevice; process.standardError = FileHandle.nullDevice
        try process.run()
        for _ in 0..<200 {
            if let string = try? String(contentsOf: directory.appendingPathComponent("port")), let value = Int(string) { port = value; return }
            try await Task.sleep(nanoseconds: 10_000_000)
        }
        throw NetworkMediaError.invalidResponse
    }
    override func tearDown() async throws {
        try await process?.terminateFixture()
        if let directory { try? FileManager.default.removeItem(at: directory) }
    }
    func testFileStationRealPOSTKeepsSessionOutOfURLAndRejectsRedirect() async throws {
        let source = try FileStationSource(address: "http://127.0.0.1:\(port)/", sid: "private+sid&body", validate: {})
        let shares = try await source.list(DAVPath())
        XCTAssertEqual(shares.map(\.path.name), ["video"])
        let redirected = try FileStationSource(address: "http://127.0.0.1:\(port)/redirect/", sid: "private+sid&body", validate: {})
        do { _ = try await redirected.list(DAVPath()); XCTFail() }
        catch { XCTAssertEqual(error as? NetworkMediaError, .redirect) }
        let log = try String(contentsOf: directory.appendingPathComponent("requests"))
        XCTAssertFalse(log.contains("forbidden")); XCTAssertFalse(log.contains("private")); XCTAssertFalse(log.contains("?"))
        XCTAssertTrue(log.contains("POST /webapi/entry.cgi list_share"))
    }
    func testFileStationRealBodyLimitAndCancellation() async throws {
        let large = try FileStationSource(address: "http://127.0.0.1:\(port)/large/", sid: "private+sid&body", validate: {})
        do { _ = try await large.list(DAVPath()); XCTFail() }
        catch { XCTAssertEqual(error as? NetworkMediaError, .responseTooLarge) }
        let slow = try FileStationSource(address: "http://127.0.0.1:\(port)/slow/", sid: "private+sid&body", validate: {})
        let task = Task { try await slow.list(DAVPath()) }
        try await Task.sleep(nanoseconds: 80_000_000); task.cancel()
        do { _ = try await task.value; XCTFail() } catch is CancellationError { }
    }
    func testPublicMediaIdentityRealHTTPNeverSendsCredentialsAndKeepsProviderDistinct() async throws {
        for (path, hint, expected) in [("jellyfin", MediaServiceProduct.jellyfin, MediaServiceProduct.jellyfin), ("emby", .jellyfin, .emby), ("plex", .plex, .plex), ("music", .navidrome, .navidrome)] {
            let candidate = MediaServiceCandidate(id:path,name:path,hint:hint,running:nil,endpoints:[URL(string:"http://127.0.0.1:\(port)/public-\(path)/")!])
            let value = try await MediaServiceProbe().inspect(candidate)
            XCTAssertEqual(value.identity?.product,expected)
        }
        for path in ["auth", "html", "redirect"] {
            let candidate = MediaServiceCandidate(id:path,name:path,hint:.jellyfin,running:nil,endpoints:[URL(string:"http://127.0.0.1:\(port)/public-\(path)/")!])
            let value = try await MediaServiceProbe().inspect(candidate)
            XCTAssertNil(value.identity)
            if path == "auth" { XCTAssertTrue(value.requiresAuthorization); XCTAssertEqual(value.reachability,.reachable) }
            if path == "redirect" { XCTAssertEqual(value.reachability,.redirect) }
        }
        let headers = try String(contentsOf:directory.appendingPathComponent("public-headers")).split(separator:"\n")
        XCTAssertEqual(headers.count,7)
        for row in headers {
            let value = try JSONSerialization.jsonObject(with:Data(row.utf8)) as! [String:Any]
            XCTAssertEqual(value["authorization"]as?Bool,false);XCTAssertEqual(value["cookie"]as?Bool,false)
        }
        XCTAssertFalse(try String(contentsOf:directory.appendingPathComponent("requests")).contains("forbidden"))
    }
    func testPublicMediaRealHTTPBodyBudgetAndCancellation() async throws {
        let large = MediaServiceCandidate(id:"large",name:"large",hint:.jellyfin,running:nil,endpoints:[URL(string:"http://127.0.0.1:\(port)/public-large/")!])
        let result = try await MediaServiceProbe().inspect(large)
        XCTAssertNil(result.identity)
        let slow = MediaServiceCandidate(id:"slow",name:"slow",hint:.jellyfin,running:nil,endpoints:[URL(string:"http://127.0.0.1:\(port)/public-slow/")!])
        let task = Task { try await MediaServiceProbe().inspect(slow) }
        try await Task.sleep(nanoseconds:80_000_000);task.cancel()
        do { _ = try await task.value;XCTFail() } catch is CancellationError { }
    }
    func testPublicMediaTLSUsesOnlyExactApprovedCertificateWithoutMutatingTrust() async throws {
        let key = directory.appendingPathComponent("owned-key.pem"), pem = directory.appendingPathComponent("owned-cert.pem"), der = directory.appendingPathComponent("owned-cert.der")
        func openssl(_ args: [String]) throws {
            let process = Process();process.executableURL=URL(fileURLWithPath:"/usr/bin/openssl");process.arguments=args
            process.standardOutput=FileHandle.nullDevice;process.standardError=FileHandle.nullDevice
            try process.run();process.waitUntilExit();XCTAssertEqual(process.terminationStatus,0)
        }
        try openssl(["req","-x509","-newkey","rsa:2048","-nodes","-keyout",key.path,"-out",pem.path,"-days","1","-subj","/CN=127.0.0.1"])
        try openssl(["x509","-in",pem.path,"-outform","DER","-out",der.path])
        let peer = Process();peer.executableURL=URL(fileURLWithPath:"/usr/bin/python3")
        peer.arguments=["-u","-c",#"""
import http.server,ssl,sys,pathlib,json
root=pathlib.Path(sys.argv[1])
class Handler(http.server.BaseHTTPRequestHandler):
 def log_message(self,*args):pass
 def do_GET(self):
  self.send_response(200);self.end_headers();self.wfile.write(json.dumps({'Id':'tls-peer','Version':'1','ProductName':'Jellyfin Server'}).encode())
server=http.server.ThreadingHTTPServer(('127.0.0.1',0),Handler)
ctx=ssl.SSLContext(ssl.PROTOCOL_TLS_SERVER);ctx.load_cert_chain(str(root/'owned-cert.pem'),str(root/'owned-key.pem'));server.socket=ctx.wrap_socket(server.socket,server_side=True)
(root/'tls-port').write_text(str(server.server_port));server.serve_forever()
"""#,directory.path];peer.standardOutput=FileHandle.nullDevice;peer.standardError=FileHandle.nullDevice
        try peer.run();defer { if peer.isRunning { peer.terminate();peer.waitUntilExit() } }
        var port: Int?
        for _ in 0..<200 {
            if let text = try? String(contentsOf:directory.appendingPathComponent("tls-port")), let value=Int(text) { port=value;break }
            try await Task.sleep(nanoseconds:10_000_000)
        }
        let url = URL(string:"https://127.0.0.1:\(try XCTUnwrap(port))/")!
        let candidate = MediaServiceCandidate(id:"tls",name:"tls",hint:.jellyfin,running:nil,endpoints:[url])
        let data = try Data(contentsOf:der)
        let accepted = try await MediaServiceProbe(transport:PublicMediaServiceHTTP(trustedCertificates:[url:data])).inspect(candidate)
        XCTAssertEqual(accepted.identity?.serverID,"tls-peer")
        let rejected = try await MediaServiceProbe(transport:PublicMediaServiceHTTP(trustedCertificates:[url:Data("wrong certificate".utf8)])).inspect(candidate)
        XCTAssertNil(rejected.identity)
        XCTAssertEqual(try Data(contentsOf:der),data)
    }
    private func client(_ path: String, credential: WebDAVCredential? = nil) throws -> WebDAVClient {
        WebDAVClient(scope: try WebDAVScope(address: "http://127.0.0.1:\(port)/\(path)/"), credential: credential)
    }

    #if DEBUG
    func testConfirmedSingleDirectoryDiagnosticOnlyReadsMatchedImagesAndLeavesFilesUntouched() async throws {
        let source = try client("artwork-tree", credential: .init(username: "test", password: "test"))
        let root = try DAVPath("合成 库"), parent = try DAVPath("合成 库/中文 % 空格")
        let target = try DAVPath("合成 库/中文 % 空格/样片.试播.mp4")
        let poster = try DAVPath("合成 库/中文 % 空格/样片.试播-poster.png")
        let backdrop = try DAVPath("合成 库/中文 % 空格/背景.png")
        let png = try XCTUnwrap(Data(base64Encoded: "iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAQAAAC1HAwCAAAAC0lEQVR42mP8/x8AAwMCAO+/l2QAAAAASUVORK5CYII="))
        let tree = directory.appendingPathComponent("artwork-tree")
        let files: [(DAVPath, Data)] = try [(target, Data("video".utf8)), (poster, png), (backdrop, png),
            (DAVPath("合成 库/中文 % 空格/样片.试播.nfo"), Data("no automatic NFO".utf8)),
            (DAVPath("合成 库/中文 % 空格/样片.试播-fanart.png"), Data("invalid PNG".utf8)),
            (DAVPath("合成 库/中文 % 空格/child/poster.png"), png), (DAVPath("合成 库/别处/banner.png"), png)]
        for (path, data) in files {
            let url = tree.appendingPathComponent(path.displayPath.trimmingCharacters(in: CharacterSet(charactersIn: "/")))
            try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
            try data.write(to: url)
        }
        let library = NetworkLibrary(name: "synthetic", scope: source.scope, root: root)
        let indexed = RemoteMediaEntry(path: target, isDirectory: false)
        let guardFiles = [directory.appendingPathComponent("media-index.json"), directory.appendingPathComponent("production-artwork.png")]
        for file in guardFiles { try png.write(to: file) }
        let allFilesBefore = try FileManager.default.subpathsOfDirectory(atPath: directory.path)
        let events = directory.appendingPathComponent("artwork-events")
        let elsewhere = RemoteMediaEntry(path: try DAVPath("outside/other.mp4"), isDirectory: false)
        do {
            _ = try await WebDAVDirectoryDiagnostic.run(source: source, library: library, target: elsewhere)
            XCTFail("Out-of-scope target reached transport")
        } catch { XCTAssertEqual(error as? NetworkMediaError, .outsideRoot) }
        XCTAssertFalse(FileManager.default.fileExists(atPath: events.path))
        let report = try await WebDAVDirectoryDiagnostic.run(source: source, library: library, target: indexed)
        XCTAssertEqual(report.listStatus, 207)
        XCTAssertEqual(report.supportedImageCount, 3)
        XCTAssertEqual(report.results.map(\.candidateCount), [1, 1])
        XCTAssertEqual(report.results.map(\.httpStatus), [200, 200])
        XCTAssertEqual(report.results.map(\.outcome), ["file-stem · decoded", "file-stem · decode-failed"])
        XCTAssertNotNil(report.results.first?.preview)
        XCTAssertNil(report.results.last?.preview)
        func hash(_ path: String) -> String { SHA256.hash(data: Data(path.utf8)).prefix(8).map { String(format: "%02x", $0) }.joined() }
        let expected = try [source.scope.directoryURL(parent).path(percentEncoded: true), source.scope.fileURL(poster).path(percentEncoded: true),
                            source.scope.fileURL(DAVPath("合成 库/中文 % 空格/样片.试播-fanart.png")).path(percentEncoded: true)].map(hash)
        let observed = try String(contentsOf: events, encoding: .utf8).split(separator: "\n").map { $0.split(separator: " ") }
        XCTAssertEqual(observed.filter { $0[1] != "401" }.map { String($0[2]) }, expected)
        XCTAssertTrue(observed.allSatisfy { expected.contains(String($0[2])) })
        XCTAssertEqual(observed.filter { $0[0] == "PROPFIND" && $0[1] == "207" }.count, 1)
        for file in guardFiles { XCTAssertEqual(try Data(contentsOf: file), png) }
        XCTAssertEqual(Set(try FileManager.default.subpathsOfDirectory(atPath: directory.path)), Set(allFilesBefore + ["artwork-events"]))
        for status in [401, 403] {
            try String(status).write(to: directory.appendingPathComponent("artwork-status"), atomically: true, encoding: .utf8)
            let denied = try await AuthenticationRequestBudget.$current.withValue(AuthenticationRequestBudget(defaults: nil)) {
                try await WebDAVDirectoryDiagnostic.run(source: source, library: library, target: indexed)
            }
            XCTAssertEqual(denied.listStatus, status)
            XCTAssertTrue(denied.results.isEmpty)
        }
    }
    #endif

    func testIncrementalArtworkAcrossWebDAVListingAuthenticationAndColdCache() async throws {
        let source = try client("artwork-tree", credential: .init(username: "test", password: "test"))
        let scope = try WebDAVScope(address: "http://127.0.0.1:\(port)/artwork-tree/")
        let storeDirectory = directory.appendingPathComponent("artwork-index")
        let cacheDirectory = directory.appendingPathComponent("artwork-cache")
        let store = NetworkLibraryStore(directory: storeDirectory)
        let trace = ArtworkTraceRecorder()
        let cache = LocalArtworkCache(directory: cacheDirectory, trace: trace.sink)
        let library = NetworkLibrary(name: "fixture", scope: scope, root: try DAVPath())
        let events = directory.appendingPathComponent("artwork-events")
        func write(_ path: String, _ data: Data = Data("video fixture".utf8)) throws {
            let url = directory.appendingPathComponent("artwork-tree").appendingPathComponent(path)
            try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
            try data.write(to: url, options: .atomic)
        }
        func image(width: Int, height: Int, hue: CGFloat) throws -> Data {
            let canvas = try XCTUnwrap(CGContext(data: nil, width: width, height: height, bitsPerComponent: 8,
                bytesPerRow: width * 4, space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue))
            canvas.setFillColor(red: hue, green: 0.22, blue: 1 - hue, alpha: 1)
            canvas.fill(CGRect(x: 0, y: 0, width: width, height: height))
            canvas.setFillColor(red: 1, green: 0.85, blue: 0.26, alpha: 1)
            canvas.fillEllipse(in: CGRect(x: width / 6, y: height / 5, width: width / 2, height: height / 2))
            let bytes = NSMutableData()
            let encoder = try XCTUnwrap(CGImageDestinationCreateWithData(bytes, "public.png" as CFString, 1, nil))
            CGImageDestinationAddImage(encoder, try XCTUnwrap(canvas.makeImage()), nil)
            XCTAssertTrue(CGImageDestinationFinalize(encoder))
            return bytes as Data
        }
        func hash(_ data: Data) -> SHA256.Digest { SHA256.hash(data: data) }
        let cachedPoster = try image(width: 90, height: 135, hue: 0.15)
        try write("旧片/旧片.mkv")
        try write("旧片/poster.png", cachedPoster)
        try await store.add(library)
        try await store.scan(library, source: source)
        let oldRows = try await store.libraries()
        let old = try XCTUnwrap(oldRows.first)
        XCTAssertFalse(try String(contentsOf: events, encoding: .utf8).contains("GET"))
        let oldImage = try await cache.data(library: old, file: old.files[0], source: source)
        XCTAssertEqual(hash(oldImage), hash(cachedPoster))

        let moviePoster = try image(width: 110, height: 165, hue: 0.82)
        let movieBanner = try image(width: 240, height: 135, hue: 0.72)
        let showPoster = try image(width: 100, height: 150, hue: 0.32)
        let showBanner = try image(width: 320, height: 180, hue: 0.41)
        let seasonPoster = try image(width: 100, height: 150, hue: 0.54)
        let seasonBanner = try image(width: 240, height: 135, hue: 0.62)
        try write("电影 % 合辑/新片.双城.mkv")
        try write("电影 % 合辑/无图 对照.mkv")
        try write("没有图片/空目录对照.mkv")
        try write("电影 % 合辑/新片 双城-poster.png", moviePoster)
        try write("电影 % 合辑/新片 双城-fanart.png", movieBanner)
        try write("新剧 旅程/poster.png", showPoster)
        try write("新剧 旅程/banner.png", showBanner)
        try write("新剧 旅程/第1季/poster.png", seasonPoster)
        try write("新剧 旅程/第1季/fanart.png", seasonBanner)
        try write("新剧 旅程/第1季/新剧 旅程 S01E01.mkv")
        try await store.scan(library, source: source)
        let updatedRows = try await store.libraries()
        let updated = try XCTUnwrap(updatedRows.first)
        XCTAssertEqual(updated.files.count, 5)
        XCTAssertEqual(updated.artworkScanVersion, NetworkLibrary.indexedBackdropVersion)
        let movie = try XCTUnwrap(updated.files.first { $0.path.name == "新片.双城.mkv" })
        let unmatched = try XCTUnwrap(updated.files.first { $0.path.name == "无图 对照.mkv" })
        let episode = try XCTUnwrap(updated.files.first { $0.metadata?.kind == .episode })
        let show = try XCTUnwrap(episode.metadata?.series)
        let empty = try XCTUnwrap(updated.files.first { $0.path.name == "空目录对照.mkv" })
        let movieBackdrop = try XCTUnwrap(LocalArtworkSelection.indexedBackdrop(file: movie, series: nil))
        let seriesBackdrop = try XCTUnwrap(LocalArtworkSelection.indexedBackdrop(file: episode, series: show))
        let episodeBackdrop = try XCTUnwrap(LocalArtworkSelection.indexedBackdrop(file: episode, series: nil))
        XCTAssertEqual(movie.metadata?.kind, .unknown)
        XCTAssertNil(unmatched.metadata?.artwork)
        XCTAssertNil(unmatched.metadata?.backdrop)
        XCTAssertEqual(seriesBackdrop.scope, .series)
        XCTAssertEqual(episodeBackdrop.scope, .season)
        for (file, siblings, outcome) in [(unmatched, [unmatched, movie], "images-present-unmatched"), (empty, [empty], "no-supported-image")] {
            let listed = try await source.list(XCTUnwrap(file.path.parent))
            XCTAssertTrue(siblings.allSatisfy { sibling in listed.contains { $0.path == sibling.path } })
            let selection = LocalArtworkSelection(siblings: listed)
            selection.traceMatch(selection.candidate(video: file), library: updated.id, item: file.path, role: "poster", trace: trace.sink)
            selection.traceMatch(selection.backdropCandidate(video: file), library: updated.id, item: file.path, role: "backdrop", trace: trace.sink)
            let id = LocalArtworkTrace.identity(library: updated.id, path: file.path)
            XCTAssertEqual(trace.events.filter { $0.id == id && $0.stage == "listing-match" }.map(\.result), [outcome, outcome])
        }

        func artwork(_ instance: LocalArtworkCache, library: NetworkLibrary, source: WebDAVClient) async throws -> [SHA256.Digest] {
            let data = try await [
                instance.data(library: library, file: movie, source: source),
                instance.backdropData(library: library, file: movie, reference: movieBackdrop.reference, source: source),
                instance.seriesData(library: library, info: show, source: source),
                instance.data(library: library, folder: show.folder, reference: seriesBackdrop.reference, role: "series-backdrop", source: source),
                instance.data(library: library, folder: XCTUnwrap(episode.path.parent),
                    reference: XCTUnwrap(episode.metadata?.seasonArtwork), role: "season-poster", source: source),
                instance.data(library: library, folder: XCTUnwrap(episode.path.parent),
                    reference: episodeBackdrop.reference, role: "season-backdrop", source: source)
            ]
            return data.map(hash)
        }
        let expected = [moviePoster, movieBanner, showPoster, showBanner, seasonPoster, seasonBanner].map(hash)
        let fresh = try await artwork(cache, library: updated, source: source)
        XCTAssertEqual(fresh, expected)
        let movieAssets = [("poster", try XCTUnwrap(movie.metadata?.artwork)), ("backdrop", movieBackdrop.reference)]
        for (role, reference) in movieAssets {
            let id = LocalArtworkTrace.identity(library: updated.id, path: reference.path)
            let observed = trace.events.filter { $0.id == id && $0.role == role }
            XCTAssertEqual(observed.map { $0.stage + ":" + $0.result }, ["cache:miss", "http:200", "read:ok", "decode:ok"])
        }
        let index = try XCTUnwrap(FileManager.default.contentsOfDirectory(at: storeDirectory, includingPropertiesForKeys: nil)
            .first { $0.pathExtension == "json" })
        let indexDigest = hash(try Data(contentsOf: index))
        let restartStore = NetworkLibraryStore(directory: storeDirectory)
        let restartedRows = try await restartStore.libraries()
        let restarted = try XCTUnwrap(restartedRows.first)
        XCTAssertEqual(restarted.files, updated.files)
        let restartCache = LocalArtworkCache(directory: cacheDirectory, trace: trace.sink)
        for status in [401, 403] {
            try await AuthenticationRequestBudget.$current.withValue(AuthenticationRequestBudget(defaults: nil)) {
                try String(status).write(to: directory.appendingPathComponent("artwork-status"), atomically: true, encoding: .utf8)
                do { try await restartStore.scan(restarted, source: source); XCTFail("Expected a rejected scan") }
                catch { XCTAssertEqual(error as? NetworkMediaError, .http(status)) }
                let before = try Data(contentsOf: events)
                let cached = try await artwork(restartCache, library: restarted, source: source)
                let old = try await restartCache.data(library: restarted, file: old.files[0], source: source)
                XCTAssertEqual(cached, expected)
                XCTAssertEqual(hash(old), hash(cachedPoster))
                XCTAssertEqual(try Data(contentsOf: events), before, "Cache hits must not issue HTTP requests")
                XCTAssertEqual(hash(try Data(contentsOf: index)), indexDigest)
                let warmed = trace.events
                for (role, reference) in movieAssets {
                    let id = LocalArtworkTrace.identity(library: restarted.id, path: reference.path)
                    XCTAssertEqual(warmed.last(where: { $0.id == id && $0.role == role })?.result, "disk-hit-decoded")
                }
                let other = NetworkLibrary(name: "unrelated", scope: scope, root: try DAVPath())
                let beforeColdRead = try Data(contentsOf: events)
                do { _ = try await restartCache.data(library: other, file: movie, source: source); XCTFail("The other library has no cached image") }
                catch {
                    if status == 401 { XCTAssertTrue(error is AuthenticationRequestBudget.Cooldown) }
                    else { XCTAssertEqual(error as? NetworkMediaError, .http(status)) }
                }
                do { _ = try await restartCache.backdropData(library: other, file: movie, reference: movieBackdrop.reference, source: source); XCTFail("The other library has no cached backdrop") }
                catch {
                    if status == 401 { XCTAssertTrue(error is AuthenticationRequestBudget.Cooldown) }
                    else { XCTAssertEqual(error as? NetworkMediaError, .http(status)) }
                }
                if status == 401 {
                    XCTAssertEqual(try Data(contentsOf: events), beforeColdRead)
                } else {
                    for (role, reference) in movieAssets {
                        let id = LocalArtworkTrace.identity(library: other.id, path: reference.path)
                        let observed = trace.events.filter { $0.id == id && $0.role == role }
                        XCTAssertEqual(observed.map { $0.stage + ":" + $0.result }, ["cache:miss", "http:403", "read:http-403"])
                    }
                }
            }
        }
        try FileManager.default.removeItem(at: directory.appendingPathComponent("artwork-status"))
        let newPoster = try image(width: 110, height: 165, hue: 0.98)
        try write("电影 % 合辑/新片 双城-poster.png", newPoster)
        try await restartStore.scan(restarted, source: source)
        let revisedRows = try await restartStore.libraries()
        let revised = try XCTUnwrap(revisedRows.first)
        let revisedFile = try XCTUnwrap(revised.files.first { $0.path == movie.path })
        let newImage = try await restartCache.data(library: revised, file: revisedFile, source: source)
        XCTAssertEqual(hash(newImage), hash(newPoster))
        try write("电影 % 合辑/无图 对照-poster.png", Data("<html>not an image</html>".utf8))
        try write("电影 % 合辑/无图 对照-fanart.png", Data("<html>also not an image</html>".utf8))
        try await restartStore.scan(revised, source: source)
        let withInvalidImage = try await restartStore.libraries()
        let invalidLibrary = try XCTUnwrap(withInvalidImage.first)
        let invalidFile = try XCTUnwrap(invalidLibrary.files.first { $0.path == unmatched.path })
        XCTAssertNotNil(invalidFile.metadata?.artwork)
        let beforeInvalidDecode = try String(contentsOf: events, encoding: .utf8)
        do { _ = try await restartCache.data(library: invalidLibrary, file: invalidFile, source: source); XCTFail("Invalid image body") }
        catch { XCTAssertEqual(error as? NetworkMediaError, .invalidArtwork) }
        let invalidBackdrop = try XCTUnwrap(invalidFile.metadata?.backdrop)
        do { _ = try await restartCache.backdropData(library: invalidLibrary, file: invalidFile, reference: invalidBackdrop, source: source); XCTFail("Invalid backdrop body") }
        catch { XCTAssertEqual(error as? NetworkMediaError, .invalidArtwork) }
        for (role, reference) in [("poster", try XCTUnwrap(invalidFile.metadata?.artwork)), ("backdrop", invalidBackdrop)] {
            let id = LocalArtworkTrace.identity(library: invalidLibrary.id, path: reference.path)
            let observed = trace.events.filter { $0.id == id && $0.role == role }
            XCTAssertEqual(observed.map { $0.stage + ":" + $0.result }, ["cache:miss", "http:200", "read:ok", "decode:invalid-artwork"])
        }
        let log = try String(contentsOf: events, encoding: .utf8)
        XCTAssertTrue(log.dropFirst(beforeInvalidDecode.count).contains("GET 200"))
        XCTAssertTrue(log.contains("PROPFIND 207")); XCTAssertTrue(log.contains("GET 200"))
        XCTAssertTrue(log.contains("PROPFIND 401")); XCTAssertTrue(log.contains("GET 403"))
    }
    func testRealHTTPBasicChallengeAndDepthOne() async throws {
        let entries = try await client("auth", credential: WebDAVCredential(username: "test", password: "test")).list(DAVPath())
        XCTAssertTrue(entries.isEmpty)
        let requests = try String(contentsOf: directory.appendingPathComponent("requests"))
        XCTAssertFalse(requests.isEmpty)
        XCTAssertTrue(requests.split(separator: "\n").allSatisfy { $0 == "PROPFIND /auth/ 1" })
    }
    func testArtworkRealGETAuthenticationVersionAndScope() async throws {
        let client = try client("", credential: .init(username: "test", password: "test"))
        let file = RemoteMediaEntry(path: try DAVPath("auth.jpg"), isDirectory: false, size: 13, etag: "\"image-v1\"")
        let data = try await client.readArtwork(LocalArtworkReference(file), root: DAVPath())
        XCTAssertEqual(data, Data("image-fixture".utf8))
        for path in ["video.mkv", "outside/a.jpg"] {
            do { _ = try await client.readArtwork(LocalArtworkReference(.init(path: DAVPath(path), isDirectory: false)), root: DAVPath("chosen")); XCTFail() } catch { }
        }
        let requests = try String(contentsOf: directory.appendingPathComponent("image-requests"))
        XCTAssertTrue(requests.contains("GET /auth.jpg \"image-v1\"")); XCTAssertFalse(requests.contains("outside")); XCTAssertFalse(requests.contains("video"))
    }
    func testArtworkRealRedirectPermissionByteBoundsAndCancellation() async throws {
        func reference(_ name: String) throws -> LocalArtworkReference { LocalArtworkReference(.init(path: try DAVPath(name + ".jpg"), isDirectory: false)) }
        let client = try client("")
        for name in ["redirect", "denied", "large-header", "large-stream"] {
            do { _ = try await client.readArtwork(reference(name), root: DAVPath()); XCTFail(name) } catch { }
        }
        let task = Task { try await client.readArtwork(reference("slow"), root: DAVPath()) }
        try await Task.sleep(nanoseconds: 100_000_000); task.cancel()
        do { _ = try await task.value; XCTFail() } catch is CancellationError { }
        let requests = try String(contentsOf: directory.appendingPathComponent("image-requests"))
        XCTAssertFalse(requests.contains("forbidden.jpg"))
    }
    func testAuthenticationRejectionWithoutCredentialsIsHTTP401() async throws {
        do { _ = try await client("auth").list(DAVPath()); XCTFail("Authentication must be required") }
        catch { XCTAssertEqual(error as? NetworkMediaError, .http(401)) }
        do { _ = try await nfoClient().readNFO(DAVPath("auth.nfo"), root: DAVPath()); XCTFail("Metadata must require authentication") }
        catch { XCTAssertEqual(error as? NetworkMediaError, .http(401)) }
    }
    func testAuthenticationRejectionAfterWrongCredentialsStopsMetadataRequests() async throws {
        try await AuthenticationRequestBudget.$current.withValue(AuthenticationRequestBudget(defaults: nil)) {
            let credential = WebDAVCredential(username: "test", password: "rejected")
            do { _ = try await client("auth", credential: credential).list(DAVPath()); XCTFail("Rejected credentials must fail") }
            catch { XCTAssertEqual(error as? NetworkMediaError, .http(401)) }
            let trace = directory.appendingPathComponent("requests")
            let before = try String(contentsOf: trace)
            do {
                _ = try await nfoClient(credential: credential).readNFO(DAVPath("auth.nfo"), root: DAVPath())
                XCTFail("Cooldown must stop metadata requests")
            } catch is AuthenticationRequestBudget.Cooldown {}
            XCTAssertEqual(try String(contentsOf: trace), before)
            XCTAssertLessThanOrEqual(before.split(separator: "\n").count, 2)
        }
    }
    func testRedirectIsNeverFollowed() async throws {
        do { _ = try await client("redirect").list(DAVPath()); XCTFail() }
        catch { XCTAssertEqual(error as? NetworkMediaError, .redirect) }
        let requests = try String(contentsOf: directory.appendingPathComponent("requests"))
        XCTAssertEqual(requests, "PROPFIND /redirect/ 1\n")
    }
    func testHTTPPermissionFailure() async throws {
        do { _ = try await client("denied").list(DAVPath()); XCTFail() }
        catch { XCTAssertEqual(error as? NetworkMediaError, .http(403)) }
    }
    func testBoundedBodyWithAndWithoutContentLength() async throws {
        for path in ["large-header", "large-stream"] {
            do { _ = try await client(path).list(DAVPath()); XCTFail(path) }
            catch { XCTAssertEqual(error as? NetworkMediaError, .responseTooLarge, path) }
        }
    }
    func testCancellationStopsOwnedRequest() async throws {
        let source = try client("slow")
        let task = Task { try await source.list(DAVPath()) }
        try await Task.sleep(nanoseconds: 80_000_000)
        task.cancel()
        do { _ = try await task.value; XCTFail() } catch is CancellationError { }
    }
    private func nfoClient(credential: WebDAVCredential? = nil) throws -> WebDAVClient {
        WebDAVClient(scope: try WebDAVScope(address: "http://127.0.0.1:\(port)/"), credential: credential)
    }
    func testRealNFOGETUsesFileURLAndNeverFollowsEmbeddedLinks() async throws {
        let source = try nfoClient(credential: WebDAVCredential(username: "test", password: "test"))
        let path = try DAVPath("auth.nfo")
        let data = try await source.readNFO(path, root: DAVPath())
        let metadata = try NFOReader.parse(data, fallback: .init(title: "x"), path: path)
        XCTAssertEqual(metadata.title, "Fixture title")
        let requests = try String(contentsOf: directory.appendingPathComponent("requests"))
        XCTAssertTrue(requests.split(separator: "\n").allSatisfy { $0 == "GET /auth.nfo -" })
    }
    func testNFOGETRejectsRedirectAndPermissionFailure() async throws {
        let source = try nfoClient()
        for (name, expected) in [("redirect.nfo", NetworkMediaError.redirect), ("denied.nfo", .http(403))] {
            do { _ = try await source.readNFO(DAVPath(name), root: DAVPath()); XCTFail() }
            catch { XCTAssertEqual(error as? NetworkMediaError, expected) }
        }
        let requests = try String(contentsOf: directory.appendingPathComponent("requests"))
        XCTAssertFalse(requests.contains("forbidden"))
    }
    func testNFOGETHasSeparateBoundAndCancellation() async throws {
        let source = try nfoClient()
        for name in ["large-header.nfo", "large-stream.nfo"] {
            do { _ = try await source.readNFO(DAVPath(name), root: DAVPath()); XCTFail() }
            catch { XCTAssertEqual(error as? NetworkMediaError, .responseTooLarge, "\(name): \(type(of: error)) / \((error as NSError).code)") }
        }
        let task = Task { try await source.readNFO(DAVPath("slow.nfo"), root: DAVPath()) }
        try await Task.sleep(nanoseconds: 80_000_000); task.cancel()
        do { _ = try await task.value; XCTFail() } catch is CancellationError { }
    }
    func testNFOClientRejectsVideosAndOutOfRootBeforeRequest() async throws {
        let source = try nfoClient()
        for name in ["Movies/a.mp4", "Other/a.nfo"] {
            do { _ = try await source.readNFO(DAVPath(name), root: DAVPath("Movies")); XCTFail() }
            catch { XCTAssertEqual(error as? NetworkMediaError, .outsideRoot) }
        }
        XCTAssertFalse(FileManager.default.fileExists(atPath: directory.appendingPathComponent("requests").path))
    }
}
#endif
