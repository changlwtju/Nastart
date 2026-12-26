#if os(macOS)
import XCTest
@testable import NetworkMedia

/// An owned HTTP peer exercises Foundation authentication, framing and cancel,
/// without reading NAS media or modifying any user account/source.
final class WebDAVMediaHTTPTests: XCTestCase {
    private var process: Process!
    private var directory: URL!
    private var port = 0
    override func setUp() async throws {
        directory = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        try await startPeer(useTLS: false)
    }

    private func startPeer(useTLS: Bool) async throws {
        process = Process(); process.executableURL = URL(fileURLWithPath: "/usr/bin/python3")
        process.arguments = ["-u", "-c", #"""
import http.server,pathlib,sys,json,time,re,hashlib,ssl,urllib.parse
root=pathlib.Path(sys.argv[1])
class Handler(http.server.BaseHTTPRequestHandler):
 protocol_version='HTTP/1.1'
 def log_message(self,*args):pass
 def empty(self,status,headers={}):
  self.send_response(status)
  for k,v in headers.items():self.send_header(k,v)
  self.send_header('Content-Length','0');self.send_header('Connection','close');self.end_headers();self.close_connection=True
 def do_POST(self):
  action=urllib.parse.parse_qs(self.rfile.read(int(self.headers['Content-Length'])).decode())
  method=action.get('method',[None])[0]
  mode=self.path.split('/')[1]
  if not mode.startswith('dsm-'):return self.empty(405)
  if method=='query':
   data={action['query'][0]:{'path':'entry.cgi','minVersion':1,'maxVersion':2}}
  elif method=='getinfo' and action.get('_sid')==['fixture+sid&private']:
   paths=json.loads(action['path'][0])
   if paths!=['/video','/video/片名 + 01.mp4']:return self.empty(400)
   changed=(root/'file-station-changed').exists()
   physical='/outside' if mode=='dsm-outside' else '/volume1/video'
   data={'files':[{'path':paths[0],'isdir':True,'additional':{'real_path':'/volume1/video'}},
                  {'path':paths[1],'isdir':False,'additional':{'real_path':physical+'/片名 + 01.mp4',
                    'size':65536,'time':{'mtime':1235 if changed else 1234}}}]}
  else:return self.empty(403)
  body=json.dumps({'success':True,'data':data}).encode()
  self.send_response(200);self.send_header('Content-Type','application/json')
  self.send_header('Content-Length',str(len(body)));self.end_headers();self.wfile.write(body)
 def do_PROPFIND(self):
  self.rfile.read(int(self.headers.get('Content-Length','0')))
  with (root/'propfind').open('a')as f:f.write(json.dumps({'path':self.path,'auth':self.headers.get('Authorization')is not None})+'\n')
  if self.path.startswith('/redirectdav/'):
   return self.empty(302,{'Location':'/unexpecteddav/'})
  if self.path.startswith('/slowdav/'):time.sleep(6)
  if self.path.startswith('/retry503/'):
   cnt=len((root/'propfind').read_text().splitlines())
   if cnt==1:return self.empty(503)
  if self.path.startswith('/scoped-dav/'):
   if self.path not in ['/scoped-dav/movies/','/scoped-dav/shows/']:return self.empty(403)
   if self.headers.get('Authorization')!='Basic dGVzdDp0ZXN0':
    return self.empty(401,{'WWW-Authenticate':'Basic realm="fixture"'})
   if self.path.endswith('/shows/') and (root/'deny-shows').exists():return self.empty(403)
   body=f'''<d:multistatus xmlns:d="DAV:">
    <d:response><d:href>{self.path}</d:href><d:propstat><d:prop><d:resourcetype><d:collection/></d:resourcetype></d:prop><d:status>HTTP/1.1 200 OK</d:status></d:propstat></d:response>
    <d:response><d:href>{self.path}updated.mkv</d:href><d:propstat><d:prop><d:resourcetype/><d:getcontentlength>65536</d:getcontentlength></d:prop><d:status>HTTP/1.1 200 OK</d:status></d:propstat></d:response>
    </d:multistatus>'''.encode()
   self.send_response(207);self.send_header('Content-Length',str(len(body)));self.end_headers();self.wfile.write(body);return
  if self.path.startswith('/authdav/'):
   if self.headers.get('Authorization')!='Basic dGVzdDp0ZXN0':
    return self.empty(401,{'WWW-Authenticate':'Basic realm="fixture"'})
   body=b'''<d:multistatus xmlns:d="DAV:">
    <d:response><d:href>/authdav/</d:href><d:propstat><d:prop><d:resourcetype><d:collection/></d:resourcetype></d:prop><d:status>HTTP/1.1 200 OK</d:status></d:propstat></d:response>
    </d:multistatus>'''
   self.send_response(207);self.send_header('Content-Length',str(len(body)));self.end_headers();self.wfile.write(body);return
  body=b'''<d:multistatus xmlns:d="DAV:">
   <d:response><d:href>/ok/</d:href><d:propstat><d:prop><d:resourcetype><d:collection/></d:resourcetype></d:prop><d:status>HTTP/1.1 200 OK</d:status></d:propstat></d:response>
   <d:response><d:href>/ok/video.mp4</d:href><d:propstat><d:prop><d:resourcetype/><d:getcontentlength>65536</d:getcontentlength></d:prop><d:status>HTTP/1.1 200 OK</d:status></d:propstat></d:response>
   </d:multistatus>'''
  if self.path in ['/retry503/','/slowdav/']:
   body=body.replace(b'/ok/',self.path.encode())
  self.send_response(207);self.send_header('Content-Length',str(len(body)));self.end_headers();self.wfile.write(body)
 def do_GET(self):
  mode=self.path.split('/')[1]
  if mode.startswith('dsm-'):return self.file_station_download(mode)
  with (root/'requests').open('a')as f:f.write(json.dumps({'path':self.path,'range':self.headers.get('Range'),'version':self.headers.get('If-Match'),'date':self.headers.get('If-Unmodified-Since'),'encoding':self.headers.get('Accept-Encoding'),'auth':self.headers.get('Authorization')is not None,'cookie':self.headers.get('Cookie')is not None})+'\n')
  sidecar={'/ok/video.nfo':b'<movie><title>Fixture</title></movie>', '/ok/poster.jpg':b'fixture-artwork'}.get(self.path)
  if sidecar is not None:
   self.send_response(200);self.send_header('Content-Length',str(len(sidecar)));self.end_headers();self.wfile.write(sidecar);return
  if mode in ['auth','reject-auth']and(self.headers.get('Authorization')!='Basic dGVzdDp0ZXN0'or mode=='reject-auth'):
   return self.empty(401,{'WWW-Authenticate':'Basic realm="fixture"'})
  if mode=='flaky-401':
   if not self.headers.get('Authorization'):
    return self.empty(401,{'WWW-Authenticate':'Basic realm="fixture"'})
   if not (root/'flaky-401-seen').exists():
    (root/'flaky-401-seen').touch()
    return self.empty(401,{'WWW-Authenticate':'Basic realm="fixture"'})
  if mode=='digest':
   auth=self.headers.get('Authorization','')
   fields={k:(v or u)for k,v,u in re.findall(r'(\w+)=(?:"([^"]*)"|([^, ]+))',auth)}
   md5=lambda x:hashlib.md5(x.encode()).hexdigest()
   expected=md5(md5('test:fixture:test')+':0123456789abcdef:'+fields.get('nc','')+':'+fields.get('cnonce','')+':auth:'+md5('GET:'+self.path))
   if not(auth.startswith('Digest ')and fields.get('username')=='test'and fields.get('uri')==self.path and fields.get('nonce')=='0123456789abcdef'and fields.get('qop')=='auth'and fields.get('response')==expected):
    return self.empty(401,{'WWW-Authenticate':'Digest realm="fixture", nonce="0123456789abcdef", algorithm=MD5, qop="auth"'})
  if mode=='redirect':return self.empty(302,{'Location':'/forbidden/video.mp4'})
  if mode=='stale':return self.empty(412)
  if mode=='denied':return self.empty(403)
  if mode=='ignored':return self.empty(200)
  if mode=='flaky-503':
   marker=root/'flaky-503-seen'
   if not marker.exists():marker.touch();return self.empty(503)
  if mode=='flaky-zero':
   marker=root/'flaky-zero-seen'
   if not marker.exists():
    marker.touch()
    self.send_response(206)
    self.send_header('Content-Range','bytes 0-31/65536')
    self.send_header('ETag','"v1"')
    self.send_header('Last-Modified','Tue, 27 Oct 2026 00:00:00 GMT')
    self.send_header('Content-Type','video/mp4')
    self.send_header('Connection','close');self.end_headers();self.close_connection=True;return
  m=re.fullmatch(r'bytes=(\d+)-(\d+)',self.headers.get('Range',''))
  if not m:return self.empty(416)
  start,end=map(int,m.groups());count=end-start+1;total=2097169 if mode in ['bridge','bridge-change']else 65536
  if not(0<=start<=end<total and count<=4194304):return self.empty(416)
  self.send_response(206)
  self.send_header('Content-Range',f'bytes {start+1 if mode=="wrong-start"else start}-{end}/{total+1 if mode=="wrong-size"else total}')
  if mode!='missing-version':self.send_header('ETag','"changed"'if mode=='changed'or(mode=='bridge-change'and start>0)else'"v1"')
  self.send_header('Last-Modified','Tue, 27 Oct 2026 00:00:00 GMT')
  self.send_header('Content-Type','application/json'if mode=='json'else'video/mp4')
  if mode=='encoded':self.send_header('Content-Encoding','gzip')
  if mode not in ['chunked','long-close','short-close']:self.send_header('Content-Length',str(count))
  if mode=='chunked':self.send_header('Transfer-Encoding','chunked')
  self.send_header('Set-Cookie','not-for-next-read=1')
  self.send_header('Connection','close');self.end_headers();self.close_connection=True
  try:
   if mode=='slow':time.sleep(3)
   body=bytes((i%251 for i in range(start,end+1)))
   if mode=='short-close':body=body[:-1]
   if mode=='long-close':body+=b'x'
   if mode=='drip':
    self.wfile.write(body[:1024]);self.wfile.flush();time.sleep(1.2);self.wfile.write(body[1024:])
   elif mode=='chunked':self.wfile.write(f'{len(body):x}\r\n'.encode()+body+b'\r\n0\r\n\r\n')
   else:self.wfile.write(body)
  except(BrokenPipeError,ConnectionResetError):pass
 def file_station_download(self,mode):
  fields=urllib.parse.parse_qs(urllib.parse.urlsplit(self.path).query)
  try:
   if json.loads(fields.pop('path')[0])!=['/video/片名 + 01.mp4']:return self.empty(403)
  except (KeyError,ValueError):return self.empty(403)
  if fields!={'api':['SYNO.FileStation.Download'],'version':['2'],'method':['download'],
       'mode':['"open"'],'_sid':['fixture+sid&private']}:return self.empty(403)
  header=self.headers.get('Range','')
  with (root/'requests').open('a') as f:f.write(json.dumps({'path':mode,'range':header})+'\n')
  if mode=='dsm-redirect':return self.empty(302,{'Location':'/forbidden/video.mp4'})
  if mode=='dsm-ignored':return self.empty(200)
  m=re.fullmatch(r'bytes=(\d+)-(\d+)',header)
  if not m or self.headers.get('Accept-Encoding')!='identity':return self.empty(416)
  start,end=map(int,m.groups())
  if not 0<=start<=end<65536:return self.empty(416)
  if mode=='dsm-change' and start>0:(root/'file-station-changed').touch()
  body=bytes((i%251 for i in range(start,end+1)))
  self.send_response(206)
  self.send_header('Content-Type','application/octet-stream')
  self.send_header('Content-Range',f'bytes {start}-{end}/{65537 if mode=="dsm-wrong-size" else 65536}')
  self.send_header('Content-Length',str(len(body)));self.end_headers();self.wfile.write(body)
server=http.server.ThreadingHTTPServer(('127.0.0.1',0),Handler);server.daemon_threads=True
if sys.argv[2]=='tls':
 context=ssl.SSLContext(ssl.PROTOCOL_TLS_SERVER)
 context.load_cert_chain(root/'cert.pem',root/'cert.key')
 server.socket=context.wrap_socket(server.socket,server_side=True)
(root/'port').write_text(str(server.server_port));server.serve_forever()
"""#, directory.path, useTLS ? "tls" : "http"]
        process.standardOutput = FileHandle.nullDevice; process.standardError = FileHandle.nullDevice
        try process.run()
        for _ in 0..<200 {
            if let value = try? String(contentsOf: directory.appendingPathComponent("port")), let port = Int(value) { self.port = port; return }
            try await Task.sleep(nanoseconds: 10_000_000)
        }
        throw URLError(.timedOut)
    }
    override func tearDown() async throws {
        try await process?.terminateFixture()
        if let directory { try? FileManager.default.removeItem(at: directory) }
    }
    private func resource(_ mode: String, dateVersion: Bool = false, useTLS: Bool = false) throws -> WebDAVMediaResource {
        let scheme = useTLS ? "https" : "http"
        var library = NetworkLibrary(name: "fixture", scope: try WebDAVScope(address: "\(scheme)://127.0.0.1:\(port)/"), root: try DAVPath(mode))
        let file = RemoteMediaEntry(path: try DAVPath(mode + "/video.mp4"), isDirectory: false, size: ["bridge", "bridge-change"].contains(mode) ? 2097169 : 65536,
                                    modified: "Tue, 27 Oct 2026 00:00:00 GMT", etag: dateVersion ? "W/\"weak\"" : "\"v1\"")
        library.files = [file]; return try WebDAVMediaResource(library: library, file: file)
    }
    private func requests() throws -> [[String: Any]] {
        guard let data = try? String(contentsOf: directory.appendingPathComponent("requests")) else { return [] }
        return try data.split(separator: "\n").map { try JSONSerialization.jsonObject(with: Data($0.utf8)) as! [String: Any] }
    }

    private func projection(_ mode: String, validate: @escaping @Sendable () async throws -> Void = {}) throws
        -> (FileStationSource, NetworkLibrary, RemoteMediaEntry) {
        let address = "http://127.0.0.1:\(port)/dsm-\(mode)"
        let source = try FileStationSource(address: address, sid: "fixture+sid&private", validate: validate)
        var library = NetworkLibrary(name: "DSM fixture", scope: try WebDAVScope(address: address),
                                     root: try DAVPath("video"), fileStationAccount: "fixture")
        let item = RemoteMediaEntry(path: try DAVPath("video/片名 + 01.mp4"), isDirectory: false, size: 65536, modified: "1234.0")
        library.files = [item]
        return (source, library, item)
    }

    func testFileStationProjectionPlaysThroughScopedLoopbackAndSeeks() async throws {
        let (source, library, item) = try projection("valid")
        let reader = try await source.playbackReader(library: library, file: item)
        let bridge = WebDAVPlaybackSession(reader: reader)
        defer { bridge.stop() }
        let url = try await bridge.start()
        let playback = try NetworkMediaPlaybackSource(library: library, file: item, playbackURL: url,
                                                      title: "Fixture", validatedReader: reader)
        XCTAssertEqual(playback.originURL.absoluteString, library.address)
        XCTAssertEqual(url.host, "127.0.0.1")
        XCTAssertNil(url.query)
        XCTAssertNil(url.user)
        let session = URLSession(configuration: .ephemeral)
        defer { session.invalidateAndCancel() }
        var request = URLRequest(url: url)
        request.setValue("bytes=32768-32771", forHTTPHeaderField: "Range")
        let (bytes, response) = try await session.data(for: request)
        XCTAssertEqual((response as? HTTPURLResponse)?.statusCode, 206)
        XCTAssertEqual(bytes, Data((32768...32771).map { UInt8($0 % 251) }))
        XCTAssertEqual(try requests().compactMap { $0["range"] as? String }, ["bytes=0-1", "bytes=32768-32771"])
    }

    func testFileStationProjectionRejectsStaleOrOutsideFileBeforeReading() async throws {
        let (source, library, item) = try projection("outside")
        do {
            _ = try await source.playbackReader(library: library, file: item)
            XCTFail("Outside real path was accepted")
        } catch { XCTAssertEqual(error as? NetworkMediaError, .outsideRoot) }
        var reindexed = library
        reindexed.files = []
        do {
            _ = try await source.playbackReader(library: reindexed, file: item)
            XCTFail("Missing index entry was accepted")
        } catch { XCTAssertEqual(error as? NetworkMediaPlaybackError, .staleFile) }
        XCTAssertTrue(try requests().isEmpty)
    }

    func testFileStationProjectionRejectsUnsupportedRangeAndRedirect() async throws {
        for mode in ["ignored", "wrong-size", "redirect"] {
            let (source, library, item) = try projection(mode)
            do {
                _ = try await source.playbackReader(library: library, file: item)
                XCTFail("Invalid byte response was accepted: \(mode)")
            } catch {
                if mode == "redirect" { XCTAssertEqual(error as? NetworkMediaError, .redirect) }
                else { XCTAssertEqual(error as? NetworkMediaPlaybackError, .invalidRangeResponse) }
            }
        }
        XCTAssertFalse(try requests().contains { ($0["path"] as? String)?.contains("forbidden") == true })
    }

    func testFileStationProjectionDropsBytesIfVersionChangesOrSessionIsRevoked() async throws {
        actor Session {
            var active = true
            func revoke() { active = false }
            func validate() throws { if !active { throw NetworkMediaError.fileStationUnavailable } }
        }
        let state = Session()
        let (source, library, item) = try projection("change", validate: { try await state.validate() })
        let reader = try await source.playbackReader(library: library, file: item)
        do {
            try await reader.stream(offset: 4, count: 5) { _ in XCTFail("Changed file delivered bytes") }
            XCTFail("Changed file was accepted")
        } catch { XCTAssertEqual(error as? NetworkMediaPlaybackError, .staleFile) }
        await state.revoke()
        let count = try requests().count
        do {
            try await reader.stream(offset: 9, count: 5) { _ in XCTFail("Revoked session delivered bytes") }
            XCTFail("Revoked session was accepted")
        } catch { XCTAssertEqual(error as? NetworkMediaError, .fileStationUnavailable) }
        XCTAssertEqual(try requests().count, count)
    }

    func testApprovedHTTPSAnchorIsUsedForListingMetadataArtworkAndRanges() async throws {
        process.terminate()
        process.waitUntilExit()
        try FileManager.default.removeItem(at: directory.appendingPathComponent("port"))

        let config = directory.appendingPathComponent("openssl.cnf")
        try """
        [req]
        distinguished_name=dn
        x509_extensions=ext
        prompt=no
        [dn]
        CN=localhost
        [ext]
        basicConstraints=critical,CA:TRUE
        keyUsage=critical,digitalSignature,keyEncipherment,keyCertSign
        extendedKeyUsage=serverAuth
        subjectAltName=DNS:localhost,IP:127.0.0.1
        """.write(to: config, atomically: true, encoding: .utf8)
        let pem = directory.appendingPathComponent("cert.pem").path
        let key = directory.appendingPathComponent("cert.key").path
        let der = directory.appendingPathComponent("cert.der")
        for arguments in [
            ["req", "-x509", "-newkey", "rsa:2048", "-nodes", "-sha256", "-days", "2",
             "-config", config.path, "-keyout", key, "-out", pem],
            ["x509", "-in", pem, "-outform", "DER", "-out", der.path]
        ] {
            let openssl = Process()
            openssl.executableURL = URL(fileURLWithPath: "/usr/bin/openssl")
            openssl.arguments = arguments
            openssl.standardOutput = FileHandle.nullDevice
            openssl.standardError = FileHandle.nullDevice
            try openssl.run()
            openssl.waitUntilExit()
            XCTAssertEqual(openssl.terminationStatus, 0)
        }
        let anchor = try Data(contentsOf: der)
        try await startPeer(useTLS: true)
        let fixturePort = port
        defer { NetworkMediaTLSAnchorRegistry.reset() }

        let scope = try WebDAVScope(address: "https://127.0.0.1:\(port)/")
        let client = WebDAVClient(scope: scope)
        NetworkMediaTLSAnchorRegistry.reset()
        do {
            _ = try await client.list(DAVPath("ok"))
            XCTFail("The untrusted fixture requires an approved certificate")
        } catch is URLError {}
        NetworkMediaTLSAnchorRegistry.register { url in
            url.host == "127.0.0.1" && url.port == fixturePort ? anchor : nil
        }
        let root = try DAVPath("ok")
        let listed = try await client.list(root)
        XCTAssertEqual(listed.map(\.path.displayPath), ["ok/video.mp4"])
        let nfo = try await client.readNFO(DAVPath("ok/video.nfo"), root: root)
        XCTAssertEqual(nfo, Data("<movie><title>Fixture</title></movie>".utf8))
        let poster = LocalArtworkReference(RemoteMediaEntry(path: try DAVPath("ok/poster.jpg"), isDirectory: false))
        let artwork = try await client.readArtwork(poster, root: root)
        XCTAssertEqual(artwork, Data("fixture-artwork".utf8))
        let media = try resource("ok", useTLS: true)
        let direct = try await media.read(offset: 2, count: 4)
        XCTAssertEqual(direct, Data([2, 3, 4, 5]))
        let reader = WebDAVMediaByteReader(resource: media, credential: nil)
        var bytes = Data()
        try await reader.stream(offset: 6, count: 4) { bytes.append($0) }
        XCTAssertEqual(bytes, Data([6, 7, 8, 9]))

        NetworkMediaTLSAnchorRegistry.register { url in
            url.host == "127.0.0.1" && url.port == fixturePort ? Data([0x00]) : nil
        }
        do {
            _ = try await client.list(DAVPath("ok"))
            XCTFail("A different pin must reject the listing")
        } catch is URLError {}
        let rejected = WebDAVMediaByteReader(resource: media, credential: nil)
        do {
            try await rejected.stream(offset: 6, count: 4) { _ in XCTFail("A different pin must reject the range") }
            XCTFail("A different pin must fail playback")
        } catch is URLError {}
        XCTAssertEqual(try requests().count, 4)
    }
    func testFiniteSeekWindowsAndChunkedBodiesUseExactBytesWithoutCookies() async throws {
        for mode in ["ok", "chunked"] {
            let resource = try resource(mode)
            for (offset, count) in [(Int64(0), 16), (32768, 4096), (65520, 16), (7, 20)] {
                let data = try await resource.read(offset: offset, count: count)
                XCTAssertEqual(data, Data((offset..<(offset + Int64(count))).map { UInt8($0 % 251) }))
            }
        }
        let rows = try requests(); XCTAssertEqual(rows.count, 8)
        XCTAssertTrue(rows.allSatisfy { $0["version"] as? String == "\"v1\"" && $0["encoding"] as? String == "identity" && $0["cookie"] as? Bool == false && $0["auth"] as? Bool == false })
        XCTAssertEqual(rows[2]["range"] as? String, "bytes=65520-65535")
        let date = try resource("date", dateVersion: true)
        _ = try await date.read(offset: 0, count: 4)
        XCTAssertEqual(try requests().last?["date"] as? String, "Tue, 27 Oct 2026 00:00:00 GMT")
    }
    func testRealBasicChallengeIsScopedAndRejectedLoginDoesNotLoop() async throws {
        try await AuthenticationRequestBudget.$current.withValue(AuthenticationRequestBudget(defaults: nil)) {
            let resource = try resource("auth"), login = WebDAVCredential(username: "test", password: "test")
            do { _ = try await resource.read(offset: 0, count: 4); XCTFail() }
            catch { XCTAssertEqual(error as? NetworkMediaError, .http(401)) }
            let data = try await resource.read(offset: 4, count: 4, credential: login)
            XCTAssertEqual(data, Data([4, 5, 6, 7]))
            // No ambient credentials from a previous resource/session.
            _ = try await self.resource("ok").read(offset: 0, count: 4)
            let rejected = try self.resource("reject-auth")
            do { _ = try await rejected.read(offset: 0, count: 4, credential: login); XCTFail() }
            catch { XCTAssertEqual(error as? NetworkMediaError, .http(401)) }
            let rows = try requests()
            XCTAssertEqual(rows.filter { ($0["path"] as? String)?.contains("reject-auth") == true }.count, 2)
            XCTAssertEqual(rows.first { ($0["path"] as? String)?.contains("/ok/") == true }?["auth"] as? Bool, false)
            XCTAssertEqual(rows.first?["auth"] as? Bool, false)
            XCTAssertTrue(rows.contains { $0["auth"] as? Bool == true })
        }
    }
    func testRejectedCredentialsShareBudgetAcrossConcurrentScanAndPlayback() async throws {
        try await AuthenticationRequestBudget.$current.withValue(AuthenticationRequestBudget(defaults: nil)) {
            let credential = WebDAVCredential(username: "test", password: "invalid-fixture")
            let client = WebDAVClient(scope: try WebDAVScope(address: "http://127.0.0.1:\(port)/"),
                                      credential: credential)
            let resource = try resource("reject-auth")
            await withTaskGroup(of: Void.self) { group in
                for _ in 0..<6 {
                    group.addTask {
                        _ = try? await client.list(DAVPath("authdav"))
                    }
                    group.addTask {
                        _ = try? await resource.read(offset: 0, count: 4, credential: credential)
                    }
                }
            }
            func listings() throws -> [[String: Any]] {
                let trace = directory.appendingPathComponent("propfind")
                guard FileManager.default.fileExists(atPath: trace.path) else { return [] }
                return try String(contentsOf: trace).split(separator: "\n").map {
                    try XCTUnwrap(JSONSerialization.jsonObject(with: Data($0.utf8)) as? [String: Any])
                }
            }
            let playbackRows = (try? requests()) ?? []
            let scanRows = try listings()
            let rejected = (playbackRows + scanRows).filter { $0["auth"] as? Bool == true }.count
            XCTAssertGreaterThan(rejected, 0)
            XCTAssertLessThanOrEqual(rejected, 2)
            XCTAssertLessThanOrEqual(playbackRows.count + scanRows.count, 4)
            XCTAssertEqual(AuthenticationRequestBudget.current.cooldown?.failures, rejected)
            _ = try? await client.list(DAVPath("authdav"))
            _ = try? await resource.read(offset: 0, count: 4, credential: credential)
            XCTAssertEqual((try? requests().count) ?? 0, playbackRows.count)
            XCTAssertEqual(try listings().count, scanRows.count)
        }
    }

    func testReaderTreatsAuthenticated401AsTerminal() async throws {
        try await AuthenticationRequestBudget.$current.withValue(AuthenticationRequestBudget(defaults: nil)) {
            let login = WebDAVCredential(username: "test", password: "test")
            let reader = WebDAVMediaByteReader(resource: try resource("flaky-401"), credential: login)
            do {
                try await reader.stream(offset: 0, count: 1) { _ in XCTFail("Rejected read delivered data") }
                XCTFail("Authenticated 401 must stop the read")
            } catch { XCTAssertEqual(error as? WebDAVPlaybackFailure, .unauthorized) }
            let rows = try requests()
            XCTAssertEqual(rows.filter { $0["auth"] as? Bool == true }.count, 1)
        }
    }

    func testUnauthorizedPreparationFailsBeforePlayerAndCooldownSendsNoRequest() async throws {
        try await AuthenticationRequestBudget.$current.withValue(AuthenticationRequestBudget(defaults: nil)) {
            let login = WebDAVCredential(username: "test", password: "test")
            let rejected = try resource("reject-auth")
            let reader = WebDAVMediaByteReader(resource: rejected, credential: login)
            let started = ProcessInfo.processInfo.systemUptime
            do {
                try await reader.prepareForPlayback()
                XCTFail("An unauthorized file must fail before player creation")
            } catch { XCTAssertEqual(error as? WebDAVPlaybackFailure, .unauthorized) }
            XCTAssertLessThan(ProcessInfo.processInfo.systemUptime - started, 2)
            let rows = try requests()
            XCTAssertEqual(rows.filter { $0["auth"] as? Bool == true }.count, 1)
            let reopen = WebDAVMediaByteReader(resource: rejected, credential: login)
            let cooldownStarted = ProcessInfo.processInfo.systemUptime
            do {
                try await reopen.prepareForPlayback()
                XCTFail("Cooling down must fail locally")
            } catch WebDAVPlaybackFailure.coolingDown(let seconds) {
                XCTAssertGreaterThan(seconds, 0)
            }
            XCTAssertLessThan(ProcessInfo.processInfo.systemUptime - cooldownStarted, 2)
            XCTAssertEqual(try requests().count, rows.count)
        }
    }

    func testRejectedReaderStopsAnotherAccountAndUpdatedPassword() async throws {
        try await AuthenticationRequestBudget.$current.withValue(AuthenticationRequestBudget(defaults: nil)) {
            let login = WebDAVCredential(username: "test", password: "old")
            let rejected = WebDAVMediaByteReader(resource: try resource("reject-auth"), credential: login)
            do {
                try await rejected.stream(offset: 0, count: 1) { _ in XCTFail() }
                XCTFail()
            } catch { XCTAssertEqual(error as? WebDAVPlaybackFailure, .unauthorized) }
            let before = try requests().count
            for credential in [WebDAVCredential(username: "different", password: "old"),
                               WebDAVCredential(username: "test", password: "new")] {
                let reader = WebDAVMediaByteReader(resource: try resource("ok"), credential: credential)
                do {
                    try await reader.stream(offset: 0, count: 1) { _ in XCTFail("Cooldown delivered data") }
                    XCTFail("Changing credential bypassed cooldown")
                } catch WebDAVPlaybackFailure.coolingDown {}
            }
            XCTAssertEqual(try requests().count, before)
        }
    }

    func testRealDigestChallengeAuthenticatesTheExactRangeResource() async throws {
        let resource = try resource("digest"), login = WebDAVCredential(username: "test", password: "test")
        let first = try await resource.read(offset: 0, count: 4, credential: login)
        let seek = try await resource.read(offset: 32768, count: 4, credential: login)
        XCTAssertEqual(first, Data([0, 1, 2, 3]))
        XCTAssertEqual(seek, Data((32768..<32772).map { UInt8($0 % 251) }))
        let rows = try requests()
        XCTAssertEqual(rows.count, 4); XCTAssertEqual(rows.filter { $0["auth"] as? Bool == true }.count, 2)
        XCTAssertTrue(rows.allSatisfy { $0["version"] as? String == "\"v1\"" && $0["cookie"] as? Bool == false })
    }
    func testRedirectStatusVersionAndRangeFailuresReturnNoMedia() async throws {
        for (mode, expected) in [("redirect", NetworkMediaError.redirect), ("denied", .http(403)), ("ignored", .http(200))] {
            do { _ = try await resource(mode).read(offset: 0, count: 32); XCTFail(mode) }
            catch { XCTAssertEqual(error as? NetworkMediaError, expected, mode) }
        }
        for mode in ["wrong-start", "wrong-size", "changed", "missing-version", "stale", "json", "encoded"] {
            do { _ = try await resource(mode).read(offset: 0, count: 32); XCTFail(mode) }
            catch { XCTAssertTrue(error is NetworkMediaPlaybackError, "\(mode): \(error)") }
        }
        XCTAssertFalse(try requests().contains { ($0["path"] as? String)?.contains("forbidden") == true })
    }
    func testShortAndOversizedBodiesNeverPublishPartialData() async throws {
        for mode in ["short-close", "long-close"] {
            do { _ = try await resource(mode).read(offset: 0, count: 32); XCTFail(mode) }
            catch {
                if mode == "short-close" { XCTAssertEqual(error as? NetworkMediaPlaybackError, .invalidRangeResponse) }
                else { XCTAssertEqual(error as? NetworkMediaError, .responseTooLarge) }
            }
        }
    }
    func testPrecancelAndInFlightCancelStopTheOwnedRead() async throws {
        let reader = try resource("ok")
        let before = try requests().count
        let cancelled = Task {
            withUnsafeCurrentTask { $0?.cancel() }
            return try await reader.read(offset: 0, count: 32)
        }
        do { _ = try await cancelled.value; XCTFail() } catch is CancellationError { }
        XCTAssertEqual(try requests().count, before)
        let slow = try resource("slow"), task = Task { try await slow.read(offset: 0, count: 32) }
        for _ in 0..<100 {
            if try requests().contains(where: { ($0["path"] as? String)?.contains("slow") == true }) { break }
            try await Task.sleep(nanoseconds: 10_000_000)
        }
        XCTAssertTrue(try requests().contains { ($0["path"] as? String)?.contains("slow") == true })
        let start = Date(); task.cancel()
        do { _ = try await task.value; XCTFail() } catch is CancellationError { }
        XCTAssertLessThan(Date().timeIntervalSince(start), 1)
    }
    func testStreamingRangeDeliversFirstChunkBeforeBodyCompletes() async throws {
        let resource = try resource("drip")
        let started = Date()
        var firstChunkAt: TimeInterval?
        var collected = Data()
        var chunks = 0
        let delivered = try await resource.streamRange(offset: 0, count: 8192, credential: nil, transport: nil) { chunk in
            if firstChunkAt == nil { firstChunkAt = Date().timeIntervalSince(started) }
            chunks += 1
            collected.append(chunk)
        }
        let finishedAt = Date().timeIntervalSince(started)
        XCTAssertEqual(delivered, 8192)
        XCTAssertEqual(collected, Data((0..<8192).map { UInt8($0 % 251) }))
        XCTAssertGreaterThan(chunks, 1)
        // The peer holds the tail back for 1.2 s; the first chunk must land
        // well before the body completes.
        XCTAssertLessThan(try XCTUnwrap(firstChunkAt), finishedAt - 0.6)
    }
    func testStreamingRangeCancellationStopsDelivery() async throws {
        let resource = try resource("drip")
        final class Box: @unchecked Sendable { var bytes = 0; var chunks = 0 }
        let box = Box()
        let task = Task {
            try await resource.streamRange(offset: 0, count: 8192, credential: nil, transport: nil) { chunk in
                box.bytes += chunk.count
                box.chunks += 1
            }
        }
        for _ in 0..<200 where box.chunks == 0 {
            try await Task.sleep(nanoseconds: 10_000_000)
        }
        XCTAssertEqual(box.chunks, 1)
        XCTAssertEqual(box.bytes, 1024)
        task.cancel()
        do { _ = try await task.value; XCTFail() } catch is CancellationError { }
        // The peer's tail arrives 1.2 s after the head; nothing more may be
        // delivered after cancellation.
        try await Task.sleep(nanoseconds: 1_500_000_000)
        XCTAssertEqual(box.chunks, 1)
        XCTAssertEqual(box.bytes, 1024)
    }
    func testSequentialWindowsGrowToTheBound() {
        XCTAssertEqual(WebDAVMediaResource.firstReadBytes, 256 * 1024)
        XCTAssertEqual(WebDAVMediaResource.nextReadBytes(after: 256 * 1024), 1024 * 1024)
        XCTAssertEqual(WebDAVMediaResource.nextReadBytes(after: 1024 * 1024), 2 * 1024 * 1024)
        XCTAssertEqual(WebDAVMediaResource.nextReadBytes(after: 2 * 1024 * 1024), WebDAVMediaResource.maximumReadBytes)
        XCTAssertEqual(WebDAVMediaResource.nextReadBytes(after: WebDAVMediaResource.maximumReadBytes), WebDAVMediaResource.maximumReadBytes)
    }
    func testLoopbackFullResponseAdvancesFiniteWindowsAndRevokesOnStop() async throws {
        let bridge = WebDAVPlaybackSession(resource: try resource("bridge"), credential: nil)
        defer { bridge.stop() }
        let url = try await bridge.start()
        XCTAssertEqual(url.host, "127.0.0.1"); XCTAssertNil(url.user); XCTAssertNil(url.password); XCTAssertNil(url.query)
        let session = URLSession(configuration: .ephemeral); defer { session.invalidateAndCancel() }
        let (data, response) = try await session.data(from: url)
        XCTAssertEqual((response as? HTTPURLResponse)?.statusCode, 200)
        XCTAssertEqual(data.count, 2097169)
        XCTAssertEqual(data, Data((0..<2097169).map { UInt8($0 % 251) }))
        let rows = try requests()
        XCTAssertEqual(rows.compactMap { $0["range"] as? String },
                       ["bytes=0-262143", "bytes=262144-1310719", "bytes=1310720-2097168"])
        bridge.stop()
        do { _ = try await bridge.start(); XCTFail() } catch is CancellationError { }
        do { _ = try await session.data(from: url); XCTFail("Revoked URL remained live") } catch { }
    }
    func testLoopbackSeekHeadAndInvalidRequestsDoNotReadOtherFiles() async throws {
        let bridge = WebDAVPlaybackSession(resource: try resource("ok"), credential: nil)
        defer { bridge.stop() }
        let url = try await bridge.start(), session = URLSession(configuration: .ephemeral)
        defer { session.invalidateAndCancel() }
        var head = URLRequest(url: url); head.httpMethod = "HEAD"
        let (empty, info) = try await session.data(for: head)
        XCTAssertTrue(empty.isEmpty); XCTAssertEqual(info.expectedContentLength, 65536); XCTAssertTrue(try requests().isEmpty)
        for (range, start, count) in [("bytes=20-23", 20, 4), ("bytes=-4", 65532, 4), ("bytes=65532-", 65532, 4)] {
            var request = URLRequest(url: url); request.setValue(range, forHTTPHeaderField: "Range")
            let (data, response) = try await session.data(for: request)
            XCTAssertEqual((response as? HTTPURLResponse)?.statusCode, 206)
            XCTAssertEqual(data, Data((start..<(start + count)).map { UInt8($0 % 251) }))
        }
        let before = try requests().count
        for range in ["bytes=65536-", "bytes=1-0", "bytes=0-1,3-4", "bytes=-0", "bytes=9223372036854775808-"] {
            var request = URLRequest(url: url); request.setValue(range, forHTTPHeaderField: "Range")
            let (data, response) = try await session.data(for: request)
            XCTAssertEqual((response as? HTTPURLResponse)?.statusCode, 416); XCTAssertTrue(data.isEmpty)
        }
        var wrong = URLComponents(url: url, resolvingAgainstBaseURL: false)!; wrong.path = "/other/video.mp4"
        let (_, denied) = try await session.data(from: wrong.url!)
        XCTAssertEqual((denied as? HTTPURLResponse)?.statusCode, 404)
        var post = URLRequest(url: url); post.httpMethod = "POST"
        let (_, disallowed) = try await session.data(for: post)
        XCTAssertEqual((disallowed as? HTTPURLResponse)?.statusCode, 405)
        XCTAssertEqual(try requests().count, before)
    }
    func testLoopbackRejectsBadUpstreamBeforeSuccessAndCancelsActiveTransfer() async throws {
        let bad = WebDAVPlaybackSession(resource: try resource("changed"), credential: nil)
        defer { bad.stop() }
        let badURL = try await bad.start(), session = URLSession(configuration: .ephemeral)
        defer { session.invalidateAndCancel() }
        var request = URLRequest(url: badURL); request.setValue("bytes=0-3", forHTTPHeaderField: "Range")
        let (data, response) = try await session.data(for: request)
        XCTAssertTrue(data.isEmpty); XCTAssertEqual((response as? HTTPURLResponse)?.statusCode, 502)
        let slow = WebDAVPlaybackSession(resource: try resource("slow"), credential: nil)
        defer { slow.stop() }
        let slowURL = try await slow.start()
        let task = Task { try await session.data(from: slowURL) }
        for _ in 0..<100 {
            if try requests().contains(where: { ($0["path"] as? String)?.contains("slow") == true }) { break }
            try await Task.sleep(nanoseconds: 10_000_000)
        }
        XCTAssertTrue(try requests().contains { ($0["path"] as? String)?.contains("slow") == true })
        slow.stop()
        do { _ = try await task.value; XCTFail("Cancelled bridge delivered media") } catch { }
    }
    func testVersionChangeBetweenWindowsClosesIncompleteBodyInsteadOfReturningEOF() async throws {
        let bridge = WebDAVPlaybackSession(resource: try resource("bridge-change"), credential: nil)
        defer { bridge.stop() }
        let url = try await bridge.start(), session = URLSession(configuration: .ephemeral)
        defer { session.invalidateAndCancel() }
        do { _ = try await session.data(from: url); XCTFail("Changed version produced a complete response") } catch { }
        // URLSession may retry a disconnected GET. Every attempted second
        // window fails the same version check; no third window is fetched.
        let rows = try requests().compactMap { $0["range"] as? String }
        XCTAssertTrue(rows.contains("bytes=262144-1310719"))
        XCTAssertEqual(Set(rows), ["bytes=0-262143", "bytes=262144-1310719"])
    }

    func testPooledAuthenticationIsDirectoryScopedAndRedirectsAreNotFollowed() async throws {
        let client = WebDAVClient(scope: try WebDAVScope(address: "http://127.0.0.1:\(port)/"),
                                  credential: WebDAVCredential(username: "test", password: "test"))
        _ = try await client.list(DAVPath("authdav"))
        _ = try await client.list(DAVPath("ok"))
        do { _ = try await client.list(DAVPath("redirectdav")); XCTFail("redirect followed") }
        catch { XCTAssertEqual(error as? NetworkMediaError, .redirect) }
        let contents = try String(contentsOf: directory.appendingPathComponent("propfind"))
        let rows = try contents.split(separator: "\n").map {
            try XCTUnwrap(JSONSerialization.jsonObject(with: Data($0.utf8)) as? [String: Any])
        }
        XCTAssertEqual(rows.compactMap { $0["path"] as? String }, ["/authdav/", "/authdav/", "/ok/", "/redirectdav/"])
        XCTAssertEqual(rows.compactMap { $0["auth"] as? Bool }, [false, true, false, false])
    }

    func testCancelledPooledListingSettlesWithoutRetryingOrStoppingAnotherListing() async throws {
        let client = WebDAVClient(scope: try WebDAVScope(address: "http://127.0.0.1:\(port)/"))
        let cancelled = expectation(description: "pooled listing cancelled")
        let slow = Task {
            do { _ = try await client.list(DAVPath("slowdav")); XCTFail("cancelled read returned") }
            catch { XCTAssertTrue(error is CancellationError) }
            cancelled.fulfill()
        }
        let trace = directory.appendingPathComponent("propfind")
        for _ in 0..<100 where !FileManager.default.fileExists(atPath: trace.path) {
            try await Task.sleep(for: .milliseconds(15))
        }
        XCTAssertTrue(FileManager.default.fileExists(atPath: trace.path))
        let good = try await client.list(DAVPath("ok"))
        slow.cancel()
        await fulfillment(of: [cancelled], timeout: 2)
        XCTAssertEqual(good.map(\.path.displayPath), ["ok/video.mp4"])
        let contents = try String(contentsOf: trace)
        XCTAssertEqual(contents.split(separator: "\n").filter { $0.contains("/slowdav/") }.count, 1)
    }

    func testLateInvalidationCannotEvictReplacementTransport() throws {
        let pool = DAVSessionPool()
        let url = try XCTUnwrap(URL(string: "http://127.0.0.1:1/"))
        let first = try XCTUnwrap(pool.transport(for: url, credential: nil))
        pool.invalidate(first)
        let replacement = try XCTUnwrap(pool.transport(for: url, credential: nil))
        XCTAssertFalse(first === replacement)
        pool.invalidate(first)
        XCTAssertTrue(replacement === pool.transport(for: url, credential: nil))
    }

    func testPooledWebDAVClientReusesBasicAuthUpFrontAndRetriesTransient503() async throws {
        let authClient = WebDAVClient(
            scope: try WebDAVScope(address: "http://127.0.0.1:\(port)/"),
            credential: WebDAVCredential(username: "test", password: "test")
        )
        _ = try await authClient.list(DAVPath("authdav"))
        _ = try await authClient.list(DAVPath("authdav"))
        let propfindRaw = try String(contentsOf: directory.appendingPathComponent("propfind"))
        let propfindRows = try propfindRaw.split(separator: "\n").map {
            try JSONSerialization.jsonObject(with: Data($0.utf8)) as! [String: Any]
        }
        // First call: unauth (401) + auth (207); second call: upfront auth (207) -> 3 total requests, not 4.
        XCTAssertEqual(propfindRows.count, 3)
        XCTAssertEqual(propfindRows.last?["auth"] as? Bool, true)

        try? FileManager.default.removeItem(at: directory.appendingPathComponent("propfind"))
        let retryClient = WebDAVClient(scope: try WebDAVScope(address: "http://127.0.0.1:\(port)/"))
        let listed = try await retryClient.list(DAVPath("retry503"))
        XCTAssertEqual(listed.map(\.path.displayPath), ["retry503/video.mp4"])
    }

    private static let scopedClient: @Sendable (NetworkLibrary) throws -> any ReadOnlyDirectorySource = { library in
        WebDAVClient(scope: try WebDAVScope(address: library.address),
                     credential: WebDAVCredential(username: "test", password: "test"))
    }

    private func listingPaths() throws -> [String] {
        let trace = try String(contentsOf: directory.appendingPathComponent("propfind"))
        return try trace.split(separator: "\n").map {
            let row = try JSONSerialization.jsonObject(with: Data($0.utf8)) as? [String: Any]
            return try XCTUnwrap(row?["path"] as? String)
        }
    }

    func testWebDAVCredentialReplacementUsesLinkedFoldersAndCommitsOnlyAfterBothSucceed() async throws {
        let scope = try WebDAVScope(address: "http://127.0.0.1:\(port)/scoped-dav/")
        let store = NetworkLibraryStore(directory: directory)
        let original = NetworkStorageConnection(name: "Existing WebDAV", scope: scope)
        try await store.addConnection(original)
        for name in ["movies", "shows"] {
            let root = try DAVPath(name)
            var library = NetworkLibrary(name: name, scope: scope, root: root, connectionID: original.id)
            library.files = [RemoteMediaEntry(path: try root.appendingLiteralName("existing.mkv"), isDirectory: false, size: 42)]
            library.lastCompletedScan = Date()
            try await store.add(library)
        }
        let oldLibraries = try await store.libraries()
        let index = directory.appendingPathComponent("libraries-v1.json")
        let oldIndex = try Data(contentsOf: index)
        let replacement = NetworkStorageConnection(name: original.name, scope: scope)
        let folders = try oldLibraries.map { (original: $0, replacement: try replacement.replacement(for: $0)) }

        let changedScope = try WebDAVScope(address: "http://127.0.0.1:\(port)/scoped-dav/other/")
        let changedAddress = NetworkStorageConnection(name: original.name, scope: changedScope)
        let changedFolders = try oldLibraries.map { (original: $0, replacement: try changedAddress.replacement(for: $0)) }
        do {
            try await store.replaceConnection(original, replacement: changedAddress, folders: changedFolders,
                                              preservingCorrections: true, source: Self.scopedClient)
            XCTFail("A changed address needs a readable starting directory")
        } catch { XCTAssertEqual(error as? NetworkMediaError, .http(403)) }
        XCTAssertEqual(try listingPaths(), ["/scoped-dav/other/"])
        try FileManager.default.removeItem(at: directory.appendingPathComponent("propfind"))

        let deny = directory.appendingPathComponent("deny-shows")
        try Data().write(to: deny)
        do {
            try await store.replaceConnection(original, replacement: replacement, folders: folders,
                                              preservingCorrections: true, source: Self.scopedClient)
            XCTFail("A rejected linked folder must stop the replacement")
        } catch { XCTAssertEqual(error as? NetworkMediaError, .http(403)) }
        XCTAssertEqual(try Data(contentsOf: index), oldIndex)
        let failedLibraries = try await store.libraries()
        let failedConnections = try await store.connections()
        XCTAssertEqual(failedLibraries, oldLibraries)
        XCTAssertEqual(failedConnections, [original])
        XCTAssertEqual(Set(try listingPaths()), ["/scoped-dav/movies/", "/scoped-dav/shows/"])

        try FileManager.default.removeItem(at: deny)
        try await store.replaceConnection(original, replacement: replacement, folders: folders,
                                          preservingCorrections: true, source: Self.scopedClient)
        let reopened = NetworkLibraryStore(directory: directory)
        let savedLibraries = try await reopened.libraries()
        let savedConnections = try await reopened.connections()
        XCTAssertEqual(savedConnections, [replacement])
        XCTAssertEqual(savedLibraries.map(\.connectionID), [replacement.id, replacement.id])
        XCTAssertEqual(savedLibraries.map(\.root), oldLibraries.map(\.root))
        XCTAssertEqual(savedLibraries.map { $0.files.map(\.path.displayPath) }, [["movies/updated.mkv"], ["shows/updated.mkv"]])
        XCTAssertEqual(Set(try listingPaths()), ["/scoped-dav/movies/", "/scoped-dav/shows/"])
    }

    func testWebDAVCredentialReplacementWithoutFoldersStillChecksStartingDirectory() async throws {
        let scope = try WebDAVScope(address: "http://127.0.0.1:\(port)/scoped-dav/")
        let store = NetworkLibraryStore(directory: directory)
        let original = NetworkStorageConnection(name: "Existing WebDAV", scope: scope)
        try await store.addConnection(original)
        let replacement = NetworkStorageConnection(name: original.name, scope: scope)
        do {
            try await store.replaceConnection(original, replacement: replacement, folders: [],
                                              preservingCorrections: true, source: Self.scopedClient)
            XCTFail("A connection without folders needs a readable starting directory")
        } catch { XCTAssertEqual(error as? NetworkMediaError, .http(403)) }
        let savedConnections = try await store.connections()
        XCTAssertEqual(savedConnections, [original])
        XCTAssertEqual(try listingPaths(), ["/scoped-dav/"])
    }

    func testByteReaderRetriesTransientFirstRequestZeroByteAnd503WithoutRetryingStaleOrDenied() async throws {
        let zeroReader = WebDAVMediaByteReader(resource: try resource("flaky-zero"), credential: nil)
        var zeroBytes = Data()
        try await zeroReader.stream(offset: 0, count: 32) { zeroBytes.append($0) }
        XCTAssertEqual(zeroBytes, Data((0..<32).map { UInt8($0 % 251) }))

        let retry503Reader = WebDAVMediaByteReader(resource: try resource("flaky-503"), credential: nil)
        var retry503Bytes = Data()
        try await retry503Reader.stream(offset: 0, count: 32) { retry503Bytes.append($0) }
        XCTAssertEqual(retry503Bytes, Data((0..<32).map { UInt8($0 % 251) }))

        let staleReader = WebDAVMediaByteReader(resource: try resource("stale"), credential: nil)
        do {
            try await staleReader.stream(offset: 0, count: 32) { _ in XCTFail("Stale file must not deliver bytes") }
            XCTFail("Expected staleFile error")
        } catch {
            XCTAssertEqual(error as? NetworkMediaPlaybackError, .staleFile)
        }

        let deniedReader = WebDAVMediaByteReader(resource: try resource("denied"), credential: nil)
        do {
            try await deniedReader.stream(offset: 0, count: 32) { _ in XCTFail("Denied file must not deliver bytes") }
            XCTFail("Expected HTTP 403 error")
        } catch {
            XCTAssertEqual(error as? NetworkMediaError, .http(403))
        }

        let rows = try requests()
        XCTAssertEqual(rows.filter { ($0["path"] as? String) == "/flaky-zero/video.mp4" }.count, 2)
        XCTAssertEqual(rows.filter { ($0["path"] as? String) == "/flaky-503/video.mp4" }.count, 2)
        XCTAssertEqual(rows.filter { ($0["path"] as? String) == "/stale/video.mp4" }.count, 1)
        XCTAssertEqual(rows.filter { ($0["path"] as? String) == "/denied/video.mp4" }.count, 1)
    }
}
#endif
