import Foundation
import Testing
@testable import ProductiveTimer

@Suite("ApiClient", .serialized)
struct ApiClientTests {

    @Test func requestAddsAuthHeaders() async throws {
        let stub = StubURLProtocol.reset()
        let client = makeClient()
        await client.setCredentials(Credentials(
            token: "tok-123",
            organizationId: "42",
            personId: "5",
            email: "x@y.com"
        ))

        stub.queueResponse(status: 200, body: Data("{}".utf8))

        _ = try await client.send(Endpoint(method: "GET", path: "ping"))

        let request = try #require(stub.lastRequest)
        #expect(request.value(forHTTPHeaderField: "X-Auth-Token") == "tok-123")
        #expect(request.value(forHTTPHeaderField: "X-Organization-Id") == "42")
        #expect(request.value(forHTTPHeaderField: "Accept") == "application/vnd.api+json")
    }

    @Test func throwsWhenNotConfigured() async {
        _ = StubURLProtocol.reset()
        let client = makeClient()
        do {
            _ = try await client.send(Endpoint(method: "GET", path: "ping"))
            Issue.record("Should have thrown")
        } catch let error as ApiError {
            if case .notConfigured = error { return }
            Issue.record("Unexpected error: \(error)")
        } catch {
            Issue.record("Unexpected error: \(error)")
        }
    }

    @Test func mapsUnauthorized() async {
        let stub = StubURLProtocol.reset()
        let client = makeClient()
        await client.setCredentials(Credentials(token: "t", organizationId: "1", personId: "1", email: "x"))

        stub.queueResponse(status: 401, body: Data())

        do {
            _ = try await client.send(Endpoint(method: "GET", path: "ping"))
            Issue.record("Should have thrown")
        } catch let error as ApiError {
            if case .unauthorized = error { return }
            Issue.record("Unexpected error: \(error)")
        } catch {
            Issue.record("Unexpected error: \(error)")
        }
    }

    @Test func retriesOn429() async throws {
        let stub = StubURLProtocol.reset()
        let client = makeClient()
        await client.setCredentials(Credentials(token: "t", organizationId: "1", personId: "1", email: "x"))

        stub.queueResponse(status: 429, body: Data(), headers: ["Retry-After": "0"])
        stub.queueResponse(status: 200, body: Data("{}".utf8))

        _ = try await client.send(Endpoint(method: "GET", path: "ping"))

        #expect(stub.requestCount == 2)
    }

    private func makeClient() -> ApiClient {
        let config = URLSessionConfiguration.ephemeral
        config.protocolClasses = [StubURLProtocol.self]
        let session = URLSession(configuration: config)
        return ApiClient(session: session)
    }
}

/// URLProtocol stub for fully-offline tests against ApiClient.
/// Uses static state because URLProtocol instances are created internally by URLSession.
final class StubURLProtocol: URLProtocol, @unchecked Sendable {
    private static let lock = NSLock()
    private static var _responses: [(status: Int, body: Data, headers: [String: String])] = []
    private static var _lastRequest: URLRequest?
    private static var _requestCount: Int = 0

    @discardableResult
    static func reset() -> StubURLProtocol.Type {
        lock.lock(); defer { lock.unlock() }
        _responses = []
        _lastRequest = nil
        _requestCount = 0
        return StubURLProtocol.self
    }

    static func queueResponse(status: Int, body: Data, headers: [String: String] = [:]) {
        lock.lock(); defer { lock.unlock() }
        _responses.append((status, body, headers))
    }

    static var lastRequest: URLRequest? {
        lock.lock(); defer { lock.unlock() }
        return _lastRequest
    }

    static var requestCount: Int {
        lock.lock(); defer { lock.unlock() }
        return _requestCount
    }

    override class func canInit(with request: URLRequest) -> Bool { true }
    override class func canonicalRequest(for request: URLRequest) -> URLRequest { request }

    override func startLoading() {
        StubURLProtocol.lock.lock()
        StubURLProtocol._lastRequest = request
        StubURLProtocol._requestCount += 1
        guard !StubURLProtocol._responses.isEmpty else {
            StubURLProtocol.lock.unlock()
            client?.urlProtocol(self, didFailWithError: NSError(domain: "stub", code: 0))
            return
        }
        let (status, body, headers) = StubURLProtocol._responses.removeFirst()
        StubURLProtocol.lock.unlock()

        let response = HTTPURLResponse(
            url: request.url!,
            statusCode: status,
            httpVersion: "HTTP/1.1",
            headerFields: headers
        )!
        client?.urlProtocol(self, didReceive: response, cacheStoragePolicy: .notAllowed)
        client?.urlProtocol(self, didLoad: body)
        client?.urlProtocolDidFinishLoading(self)
    }

    override func stopLoading() {}
}
