import Foundation

enum ApiError: Error, CustomStringConvertible {
    case notConfigured
    case unauthorized
    case rateLimited(retryAfter: TimeInterval?)
    case http(status: Int, body: String)
    case decoding(Error)
    case transport(Error)

    var description: String {
        switch self {
        case .notConfigured: return "No credentials configured"
        case .unauthorized: return "Unauthorized — check your API token"
        case .rateLimited(let r): return "Rate limited (retry after \(r ?? 0)s)"
        case .http(let s, let b): return "HTTP \(s): \(b.prefix(200))"
        case .decoding(let e): return "Decoding error: \(e)"
        case .transport(let e): return "Network error: \(e.localizedDescription)"
        }
    }
}

actor ApiClient {
    private let session: URLSession
    private let baseURL: URL
    private var credentials: Credentials?

    init(session: URLSession = .shared,
         baseURL: URL = URL(string: "https://api.productive.io/api/v2/")!) {
        self.session = session
        self.baseURL = baseURL
    }

    func setCredentials(_ credentials: Credentials?) {
        self.credentials = credentials
    }

    /// Execute a request and return the raw body bytes. Handles auth + one 429 retry.
    func send(_ endpoint: Endpoint) async throws -> Data {
        guard let credentials else { throw ApiError.notConfigured }
        let request = try makeRequest(endpoint, credentials: credentials)
        let debug = ProcessInfo.processInfo.environment["PT_DEBUG_API"] != nil
        if debug, let body = endpoint.body,
           let bodyData = try? JSONSerialization.data(withJSONObject: body, options: [.prettyPrinted]),
           let bodyString = String(data: bodyData, encoding: .utf8) {
            NSLog("[PT_DEBUG_API] %@ %@ request body:\n%@", endpoint.method, endpoint.path, bodyString)
        }
        do {
            let data = try await execute(request, attempt: 1)
            if debug {
                let bodyString = String(data: data, encoding: .utf8) ?? "<binary>"
                NSLog("[PT_DEBUG_API] %@ %@ → %@", endpoint.method, endpoint.path, bodyString)
            }
            return data
        } catch {
            if debug {
                NSLog("[PT_DEBUG_API] %@ %@ FAILED: %@", endpoint.method, endpoint.path, "\(error)")
            }
            throw error
        }
    }

    private func execute(_ request: URLRequest, attempt: Int) async throws -> Data {
        let (data, response): (Data, URLResponse)
        do {
            (data, response) = try await session.data(for: request)
        } catch {
            throw ApiError.transport(error)
        }
        guard let http = response as? HTTPURLResponse else {
            throw ApiError.http(status: -1, body: "")
        }
        switch http.statusCode {
        case 200..<300:
            return data
        case 401, 403:
            throw ApiError.unauthorized
        case 429:
            let retryAfter = (http.value(forHTTPHeaderField: "Retry-After")).flatMap(TimeInterval.init)
            if attempt == 1 {
                let sleepSeconds = retryAfter ?? 2
                try await Task.sleep(nanoseconds: UInt64(sleepSeconds * 1_000_000_000))
                return try await execute(request, attempt: 2)
            }
            throw ApiError.rateLimited(retryAfter: retryAfter)
        default:
            let body = String(data: data, encoding: .utf8) ?? ""
            throw ApiError.http(status: http.statusCode, body: body)
        }
    }

    private func makeRequest(_ endpoint: Endpoint, credentials: Credentials) throws -> URLRequest {
        var components = URLComponents(
            url: baseURL.appendingPathComponent(endpoint.path),
            resolvingAgainstBaseURL: false
        )!
        if !endpoint.query.isEmpty {
            components.queryItems = endpoint.query.map(URLQueryItem.init(name:value:))
        }
        guard let url = components.url else {
            throw ApiError.http(status: -1, body: "bad url")
        }
        var request = URLRequest(url: url)
        request.httpMethod = endpoint.method
        request.setValue(credentials.token, forHTTPHeaderField: "X-Auth-Token")
        request.setValue(credentials.organizationId, forHTTPHeaderField: "X-Organization-Id")
        request.setValue("application/vnd.api+json", forHTTPHeaderField: "Accept")
        if let body = endpoint.body {
            request.httpBody = try JSONSerialization.data(withJSONObject: body)
            request.setValue("application/vnd.api+json", forHTTPHeaderField: "Content-Type")
        }
        return request
    }
}

/// Lightweight description of an HTTP call.
struct Endpoint {
    let method: String
    let path: String
    let query: [(String, String)]
    let body: [String: Any]?

    init(method: String, path: String, query: [(String, String)] = [], body: [String: Any]? = nil) {
        self.method = method
        self.path = path
        self.query = query
        self.body = body
    }
}
