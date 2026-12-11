// ---------------------------------------------------------------------------
// Package.swift  (Copy this to a proper Package.swift for SPM integration)
// ---------------------------------------------------------------------------
// // swift-tools-version: 5.9
// import PackageDescription
//
// let package = Package(
//     name: "IPWho",
//     platforms: [.iOS(.v15), .macOS(.v12), .tvOS(.v15), .watchOS(.v8)],
//     products: [.library(name: "IPWho", targets: ["IPWho"])],
//     dependencies: [],
//     targets: [.target(name: "IPWho", dependencies: [])]
// )
// ---------------------------------------------------------------------------

import Foundation
#if canImport(FoundationNetworking)
import FoundationNetworking
#endif

// MARK: - Error Type

/// Errors that can occur when using the IPWho API.
public enum IPWhoError: Error, LocalizedError, Sendable {
    /// Network / transport-level failure.
    case networkError(Error)
    /// The server returned an unsuccessful HTTP status code.
    case httpError(statusCode: Int, message: String)
    /// The API responded with `success: false` and a message.
    case apiError(message: String)
    /// Rate limit exceeded (HTTP 429).
    case rateLimitExceeded(message: String)
    /// The IP was not found (HTTP 404).
    case notFound(message: String)
    /// Failed to decode the JSON response.
    case decodingError(Error)
    /// Unexpected or malformed response.
    case invalidResponse

    public var errorDescription: String? {
        switch self {
        case .networkError(let err):
            return "Network error: \(err.localizedDescription)"
        case .httpError(let code, let msg):
            return "HTTP \(code): \(msg)"
        case .apiError(let msg):
            return "API error: \(msg)"
        case .rateLimitExceeded(let msg):
            return "Rate limit exceeded: \(msg)"
        case .notFound(let msg):
            return "Not found: \(msg)"
        case .decodingError(let err):
            return "Decoding error: \(err.localizedDescription)"
        case .invalidResponse:
            return "Invalid response from server"
        }
    }
}

// MARK: - Response Format

/// Supported API response formats.
public enum ResponseFormat: String, Sendable {
    case json = "json"
    case xml  = "xml"
    case csv  = "csv"
}

// MARK: - GeoLocation

/// Geographic location data for the queried IP.
public struct GeoLocation: Codable, Sendable {
    public let continent: String?
    public let continentCode: String?
    public let country: String?
    public let countryCode: String?
    public let capital: String?
    public let region: String?
    public let regionCode: String?
    public let city: String?
    public let postalCode: String?
    public let dialCode: String?
    public let isInEu: Bool?
    public let latitude: Double?
    public let longitude: Double?
    public let accuracyRadius: Double?

    public init(
        continent: String? = nil,
        continentCode: String? = nil,
        country: String? = nil,
        countryCode: String? = nil,
        capital: String? = nil,
        region: String? = nil,
        regionCode: String? = nil,
        city: String? = nil,
        postalCode: String? = nil,
        dialCode: String? = nil,
        isInEu: Bool? = nil,
        latitude: Double? = nil,
        longitude: Double? = nil,
        accuracyRadius: Double? = nil
    ) {
        self.continent = continent
        self.continentCode = continentCode
        self.country = country
        self.countryCode = countryCode
        self.capital = capital
        self.region = region
        self.regionCode = regionCode
        self.city = city
        self.postalCode = postalCode
        self.dialCode = dialCode
        self.isInEu = isInEu
        self.latitude = latitude
        self.longitude = longitude
        self.accuracyRadius = accuracyRadius
    }

    enum CodingKeys: String, CodingKey {
        case continent
        case continentCode = "continent_code"
        case country
        case countryCode = "country_code"
        case capital
        case region
        case regionCode = "region_code"
        case city
        case postalCode = "postal_Code"
        case dialCode = "dial_code"
        case isInEu = "is_in_eu"
        case latitude
        case longitude
        case accuracyRadius = "accuracy_radius"
    }

    private enum APIKeys: String, CodingKey {
        case continentCode, countryCode, regionCode
    }

    public init(from decoder: Decoder) throws {
        let published = try decoder.container(keyedBy: CodingKeys.self)
        let wire = try decoder.container(keyedBy: APIKeys.self)
        continent = try published.decodeIfPresent(String.self, forKey: .continent)
        continentCode = try wire.contains(.continentCode)
            ? wire.decodeIfPresent(String.self, forKey: .continentCode)
            : published.decodeIfPresent(String.self, forKey: .continentCode)
        country = try published.decodeIfPresent(String.self, forKey: .country)
        countryCode = try wire.contains(.countryCode)
            ? wire.decodeIfPresent(String.self, forKey: .countryCode)
            : published.decodeIfPresent(String.self, forKey: .countryCode)
        capital = try published.decodeIfPresent(String.self, forKey: .capital)
        region = try published.decodeIfPresent(String.self, forKey: .region)
        regionCode = try wire.contains(.regionCode)
            ? wire.decodeIfPresent(String.self, forKey: .regionCode)
            : published.decodeIfPresent(String.self, forKey: .regionCode)
        city = try published.decodeIfPresent(String.self, forKey: .city)
        postalCode = try published.decodeIfPresent(String.self, forKey: .postalCode)
        dialCode = try published.decodeIfPresent(String.self, forKey: .dialCode)
        isInEu = try published.decodeIfPresent(Bool.self, forKey: .isInEu)
        latitude = try published.decodeIfPresent(Double.self, forKey: .latitude)
        longitude = try published.decodeIfPresent(Double.self, forKey: .longitude)
        accuracyRadius = try published.decodeIfPresent(Double.self, forKey: .accuracyRadius)
    }
}

// MARK: - Timezone

/// Timezone information for the queried IP.
public struct Timezone: Codable, Sendable {
    public let timeZone: String?
    public let abbr: String?
    public let offset: Int?
    public let isDst: Bool?
    public let utc: String?
    public let currentTime: String?

    public init(
        timeZone: String? = nil,
        abbr: String? = nil,
        offset: Int? = nil,
        isDst: Bool? = nil,
        utc: String? = nil,
        currentTime: String? = nil
    ) {
        self.timeZone = timeZone
        self.abbr = abbr
        self.offset = offset
        self.isDst = isDst
        self.utc = utc
        self.currentTime = currentTime
    }

    enum CodingKeys: String, CodingKey {
        case timeZone = "time_zone"
        case abbr
        case offset
        case isDst = "is_dst"
        case utc
        case currentTime = "current_time"
    }
}

// MARK: - Flag

/// Flag information for the IP's country.
public struct Flag: Codable, Sendable {
    public let flagIcon: String?
    public let flagUnicode: String?

    public init(flagIcon: String? = nil, flagUnicode: String? = nil) {
        self.flagIcon = flagIcon
        self.flagUnicode = flagUnicode
    }

    enum CodingKeys: String, CodingKey {
        case flagIcon = "flag_Icon"
        case flagUnicode = "flag_unicode"
    }
}

// MARK: - Currency

/// Currency information for the IP's country.
public struct Currency: Codable, Sendable {
    public let code: String?
    public let symbol: String?
    public let name: String?
    public let namePlural: String?
    public let hexUnicode: String?

    public init(
        code: String? = nil,
        symbol: String? = nil,
        name: String? = nil,
        namePlural: String? = nil,
        hexUnicode: String? = nil
    ) {
        self.code = code
        self.symbol = symbol
        self.name = name
        self.namePlural = namePlural
        self.hexUnicode = hexUnicode
    }

    enum CodingKeys: String, CodingKey {
        case code
        case symbol
        case name
        case namePlural = "name_plural"
        case hexUnicode = "hex_unicode"
    }
}

// MARK: - Connection

/// Network connection details for the queried IP.
public struct Connection: Codable, Sendable {
    public let asnNumber: Int?
    public let asnOrg: String?
    public let isp: String?
    public let org: String?
    public let domain: String?
    public let connectionType: String?

    public init(
        asnNumber: Int? = nil,
        asnOrg: String? = nil,
        isp: String? = nil,
        org: String? = nil,
        domain: String? = nil,
        connectionType: String? = nil
    ) {
        self.asnNumber = asnNumber
        self.asnOrg = asnOrg
        self.isp = isp
        self.org = org
        self.domain = domain
        self.connectionType = connectionType
    }

    enum CodingKeys: String, CodingKey {
        case asnNumber = "asn_number"
        case asnOrg = "asn_org"
        case isp
        case org
        case domain
        case connectionType = "connection_type"
    }
}

// MARK: - Security

/// Security / threat intelligence for the queried IP.
public struct Security: Codable, Sendable {
    public let isVpn: Bool?
    public let isTor: Bool?
    /// One of: "low", "medium", "high"
    public let isThreat: String?

    public init(isVpn: Bool? = nil, isTor: Bool? = nil, isThreat: String? = nil) {
        self.isVpn = isVpn
        self.isTor = isTor
        self.isThreat = isThreat
    }

    enum CodingKeys: String, CodingKey {
        case isVpn
        case isTor
        case isThreat
    }
}

// MARK: - User Agent Sub-types

public struct Browser: Codable, Sendable {
    public let name: String?
    public let version: String?

    public init(name: String? = nil, version: String? = nil) {
        self.name = name
        self.version = version
    }
}

public struct Engine: Codable, Sendable {
    public let name: String?
    public let version: String?

    public init(name: String? = nil, version: String? = nil) {
        self.name = name
        self.version = version
    }
}

public struct OS: Codable, Sendable {
    public let name: String?
    public let version: String?

    public init(name: String? = nil, version: String? = nil) {
        self.name = name
        self.version = version
    }
}

public struct Device: Codable, Sendable {
    public let type: String?
    public let vendor: String?
    public let model: String?

    public init(type: String? = nil, vendor: String? = nil, model: String? = nil) {
        self.type = type
        self.vendor = vendor
        self.model = model
    }
}

public struct CPU: Codable, Sendable {
    public let architecture: String?

    public init(architecture: String? = nil) {
        self.architecture = architecture
    }
}

// MARK: - UserAgent

/// Details parsed from the request's own User-Agent header (here, the SDK's).
public struct UserAgent: Codable, Sendable {
    public let browser: Browser?
    public let engine: Engine?
    public let os: OS?
    public let device: Device?
    public let cpu: CPU?

    public init(
        browser: Browser? = nil,
        engine: Engine? = nil,
        os: OS? = nil,
        device: Device? = nil,
        cpu: CPU? = nil
    ) {
        self.browser = browser
        self.engine = engine
        self.os = os
        self.device = device
        self.cpu = cpu
    }
}

// MARK: - GeoData (the `data` payload)

/// The `data` object inside a successful `IpGeoResponse`.
public struct GeoData: Codable, Sendable {
    public let ip: String
    public let geoLocation: GeoLocation?
    public let timezone: Timezone?
    public let flag: Flag?
    public let currency: Currency?
    public let connection: Connection?
    public let security: Security?
    public let userAgent: UserAgent?

    public init(
        ip: String,
        geoLocation: GeoLocation? = nil,
        timezone: Timezone? = nil,
        flag: Flag? = nil,
        currency: Currency? = nil,
        connection: Connection? = nil,
        security: Security? = nil,
        userAgent: UserAgent? = nil
    ) {
        self.ip = ip
        self.geoLocation = geoLocation
        self.timezone = timezone
        self.flag = flag
        self.currency = currency
        self.connection = connection
        self.security = security
        self.userAgent = userAgent
    }

    enum CodingKeys: String, CodingKey {
        case ip
        case geoLocation
        case timezone
        case flag
        case currency
        case connection
        case security
        case userAgent
    }

    public init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        // `ip` is missing when a `fields` filter leaves it out.
        ip = try container.decodeIfPresent(String.self, forKey: .ip) ?? ""
        geoLocation = try container.decodeIfPresent(GeoLocation.self, forKey: .geoLocation)
        timezone = try container.decodeIfPresent(Timezone.self, forKey: .timezone)
        flag = try container.decodeIfPresent(Flag.self, forKey: .flag)
        currency = try container.decodeIfPresent(Currency.self, forKey: .currency)
        connection = try container.decodeIfPresent(Connection.self, forKey: .connection)
        security = try container.decodeIfPresent(Security.self, forKey: .security)
        userAgent = try container.decodeIfPresent(UserAgent.self, forKey: .userAgent)
    }
}

// MARK: - IpGeoResponse (top-level)

/// Top-level response from the IPWho API.
public struct IpGeoResponse: Codable, Sendable {
    public let success: Bool
    public let data: GeoData?
    /// Present only when `success` is `false`.
    public let message: String?

    /// Machine-readable error code returned by the API, when present.
    public let error: String?

    public init(success: Bool, data: GeoData? = nil, message: String? = nil) {
        self.init(success: success, data: data, message: message, error: nil)
    }

    public init(success: Bool, data: GeoData? = nil, message: String? = nil, error: String?) {
        self.success = success
        self.data = data
        self.message = message
        self.error = error
    }
}

// MARK: - ErrorResponse

/// Error payload returned on non-200 responses.
public struct ErrorResponse: Codable, Sendable {
    public let success: Bool
    public let message: String?
}

// MARK: - Bulk Response

/// Response from the `/bulk/{bulkIP}` endpoint.
public struct BulkResponse: Codable, Sendable {
    public let success: Bool
    public let data: BulkData?

    public init(success: Bool, data: BulkData? = nil) {
        self.success = success
        self.data = data
    }
}

public struct BulkData: Codable, Sendable {
    public let responseArray: [IpGeoResponse]?

    public init(responseArray: [IpGeoResponse]? = nil) {
        self.responseArray = responseArray
    }

    private enum CodingKeys: String, CodingKey {
        case responseArray
    }

    public init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        responseArray = try container
            .decodeIfPresent([BulkRow].self, forKey: .responseArray)?
            .map(\.response)
    }
}

/// One bulk result. The API sends each row flat:
/// `{success, ip, geoLocation, ...}` or `{success: false, ip, message}`.
/// A row already nested under `data` is accepted too.
private struct BulkRow: Decodable {
    let response: IpGeoResponse

    private enum CodingKeys: String, CodingKey {
        case success
        case data
        case message
        case error
        case ip
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        let success = try container.decode(Bool.self, forKey: .success)
        let message = try container.decodeIfPresent(String.self, forKey: .message)
        let error = try container.decodeIfPresent(String.self, forKey: .error)
        var data = try container.decodeIfPresent(GeoData.self, forKey: .data)
        if data == nil, let _ = try container.decodeIfPresent(String.self, forKey: .ip) {
            data = try GeoData(from: decoder)
        }
        response = IpGeoResponse(success: success, data: data, message: message, error: error)
    }
}

#if canImport(FoundationNetworking) && compiler(<6.0)
/// Lets task cancellation reach the underlying `URLSessionDataTask`.
private final class TaskHandle: @unchecked Sendable {
    private let lock = NSLock()
    private var task: URLSessionDataTask?
    private var isCancelled = false

    func start(_ task: URLSessionDataTask) {
        lock.lock()
        self.task = task
        let cancelNow = isCancelled
        lock.unlock()
        task.resume()
        if cancelNow { task.cancel() }
    }

    func cancel() {
        lock.lock()
        isCancelled = true
        let current = task
        lock.unlock()
        current?.cancel()
    }
}
#endif

// MARK: - IPWhoClient

/// Swift client for the IPWho IP Geolocation API.
///
/// Usage:
/// ```swift
/// let client = IPWhoClient(apiKey: "sk.xxxx")
/// let result = try await client.lookup(ip: "8.8.8.8")
/// print(result.data?.geoLocation?.city ?? "unknown")
/// ```
public final class IPWhoClient: Sendable {
    private let apiKey: String
    private let baseURL: URL
    private let session: URLSession
    private let decoder: JSONDecoder

    public init(
        apiKey: String,
        baseURL: URL = URL(string: "https://api.ipwho.org")!,
        session: URLSession = .shared
    ) {
        // The key is sent in a header, so drop stray newlines and spaces.
        self.apiKey = apiKey.trimmingCharacters(in: .whitespacesAndNewlines)
        self.baseURL = baseURL
        self.session = session
        self.decoder = JSONDecoder()
    }

    // MARK: - Public API

    /// Look up geolocation data for a specific IP address.
    /// - Parameters:
    ///   - ip: IPv4 or IPv6 address.
    ///   - format: Response format (default: `.json`). CSV and XML payloads return raw text.
    ///   - fields: Optional comma-separated field filter (e.g. `"geoLocation,timezone"`).
    /// - Returns: `IpGeoResponse` with nested data.
    public func lookup(
        ip: String,
        format: ResponseFormat = .json,
        fields: String? = nil
    ) async throws -> IpGeoResponse {
        let path = "/ip/\(ip)"
        return try await performRequest(path: path, format: format, fields: fields)
    }

    /// Look up geolocation data for the caller's own IP address.
    /// - Parameters:
    ///   - format: Response format (default: `.json`).
    ///   - fields: Optional comma-separated field filter.
    /// - Returns: `IpGeoResponse` with nested data.
    public func me(
        format: ResponseFormat = .json,
        fields: String? = nil
    ) async throws -> IpGeoResponse {
        return try await performRequest(path: "/me", format: format, fields: fields)
    }

    /// Perform a bulk IP lookup.
    /// - Parameter ips: Array of IPv4/IPv6 addresses.
    /// - Returns: Rows in server order. Inspect each row's success, message and error code.
    public func bulk(ips: [String]) async throws -> BulkResponse {
        guard !ips.isEmpty else {
            throw IPWhoError.apiError(message: "IP list must not be empty")
        }
        let bulkParam = ips.joined(separator: ",")
        let path = "/bulk/\(bulkParam)"
        return try await performBulkRequest(path: path)
    }

    // MARK: - Internal

    private func performRequest(
        path: String,
        format: ResponseFormat,
        fields: String?
    ) async throws -> IpGeoResponse {
        let url = try buildURL(path: path, format: format, fields: fields)
        let (data, response) = try await send(makeRequest(url))
        try validateHTTPResponse(response, data: data)

        if format != .json {
            guard let text = String(data: data, encoding: .utf8) else {
                throw IPWhoError.invalidResponse
            }
            // A JSON envelope can come back even when CSV or XML was requested.
            let envelope = (try? JSONSerialization.jsonObject(with: data)) as? [String: Any]
            if envelope?["success"] == nil {
                return IpGeoResponse(success: true, data: GeoData(ip: text), message: nil)
            }
        }

        do {
            let wrapper = try decoder.decode(IpGeoResponse.self, from: data)
            if !wrapper.success {
                let detail = redactCredential(in: wrapper.message ?? wrapper.error)
                throw IPWhoError.apiError(message: detail ?? "API returned success=false")
            }
            return redactErrors(in: wrapper)
        } catch let error as IPWhoError {
            throw error
        } catch {
            throw IPWhoError.decodingError(error)
        }
    }

    private func performBulkRequest(path: String) async throws -> BulkResponse {
        let url = try buildURL(path: path, format: .json, fields: nil)
        let (data, response) = try await send(makeRequest(url))
        try validateHTTPResponse(response, data: data)

        do {
            let wrapper = try decoder.decode(BulkResponse.self, from: data)
            if !wrapper.success {
                let body = try? decoder.decode(APIErrorBody.self, from: data)
                let detail = redactCredential(in: body?.message ?? body?.error)
                throw IPWhoError.apiError(message: detail ?? "Bulk API returned success=false")
            }
            guard let rows = wrapper.data?.responseArray else { return wrapper }
            return BulkResponse(success: true, data: BulkData(responseArray: rows.map(redactErrors)))
        } catch let error as IPWhoError {
            throw error
        } catch {
            throw IPWhoError.decodingError(error)
        }
    }

    private func redactCredential(in detail: String?) -> String? {
        guard !apiKey.isEmpty else { return detail }
        return detail?.replacingOccurrences(of: apiKey, with: "[REDACTED]")
    }

    private func redactErrors(in row: IpGeoResponse) -> IpGeoResponse {
        return IpGeoResponse(
            success: row.success, data: row.data,
            message: redactCredential(in: row.message), error: redactCredential(in: row.error)
        )
    }

    private func makeRequest(_ url: URL) -> URLRequest {
        var request = URLRequest(url: url)
        request.setValue("application/json", forHTTPHeaderField: "Accept")
        request.setValue("Bearer \(apiKey)", forHTTPHeaderField: "Authorization")
        request.setValue("ipwho-swift-sdk/2.0.0", forHTTPHeaderField: "User-Agent")
        return request
    }

    private func send(_ request: URLRequest) async throws -> (Data, URLResponse) {
        #if canImport(FoundationNetworking) && compiler(<6.0)
        // Foundation on Linux has no `URLSession.data(for:)` before Swift 6.0.
        let handle = TaskHandle()
        let session = self.session
        return try await withTaskCancellationHandler {
            try await withCheckedThrowingContinuation { continuation in
                let task = session.dataTask(with: request) { data, response, error in
                    if let error = error {
                        continuation.resume(throwing: error)
                    } else if let data = data, let response = response {
                        continuation.resume(returning: (data, response))
                    } else {
                        continuation.resume(throwing: IPWhoError.invalidResponse)
                    }
                }
                handle.start(task)
            }
        } onCancel: {
            handle.cancel()
        }
        #else
        return try await session.data(for: request)
        #endif
    }

    private func buildURL(
        path: String,
        format: ResponseFormat,
        fields: String?
    ) throws -> URL {
        guard var components = URLComponents(url: baseURL.appendingPathComponent(path),
                                             resolvingAgainstBaseURL: false) else {
            throw IPWhoError.invalidResponse
        }
        // Keep gateway routing parameters and their original percent encoding.
        let reservedNames: Set<String> = ["apikey", "format", "get"]
        let gatewayItems = (components.percentEncodedQueryItems ?? []).filter { item in
            let name = item.name.removingPercentEncoding ?? item.name
            return !reservedNames.contains(name.lowercased())
        }
        var queryItems: [URLQueryItem] = []
        if format != .json {
            queryItems.append(URLQueryItem(name: "format", value: format.rawValue))
        }
        if let fields = fields, !fields.isEmpty {
            queryItems.append(URLQueryItem(name: "get", value: fields))
        }
        components.queryItems = queryItems
        let encodedItems = gatewayItems + (components.percentEncodedQueryItems ?? [])
        components.percentEncodedQueryItems = encodedItems.isEmpty ? nil : encodedItems
        components.fragment = nil
        guard let url = components.url else {
            throw IPWhoError.invalidResponse
        }
        return url
    }

    private func validateHTTPResponse(_ urlResponse: URLResponse, data: Data) throws {
        guard let httpResponse = urlResponse as? HTTPURLResponse else {
            throw IPWhoError.invalidResponse
        }
        guard httpResponse.statusCode != 200 else { return }
        let body = try? decoder.decode(APIErrorBody.self, from: data)
        let detail = redactCredential(in: body?.message ?? body?.error)
        switch httpResponse.statusCode {
        case 404:
            throw IPWhoError.notFound(message: detail ?? "IP not found")
        case 429:
            throw IPWhoError.rateLimitExceeded(message: detail ?? "Rate limit exceeded")
        default:
            throw IPWhoError.httpError(statusCode: httpResponse.statusCode, message: detail ?? "Unknown error")
        }
    }
}

/// The parts of a non-200 body that explain the failure.
private struct APIErrorBody: Decodable {
    let message: String?
    let error: String?
}

// MARK: - Example Usage

// import IPWho
//
// let client = IPWhoClient(apiKey: ProcessInfo.processInfo.environment["IPWHO_API_KEY"] ?? "sk.xxxx")
//
// Task {
//     do {
//         // Single IP lookup
//         let result = try await client.lookup(ip: "8.8.8.8")
//         if let gl = result.data?.geoLocation {
//             print("\(result.data?.ip ?? "") → \(gl.city ?? ""), \(gl.country ?? "")")
//         }
//
//         // Self lookup
//         let me = try await client.me()
//         print("My IP: \(me.data?.ip ?? "unknown")")
//
//         // Bulk lookup
//         let bulk = try await client.bulk(ips: ["8.8.8.8", "1.1.1.1"])
//         if let items = bulk.data?.responseArray {
//             for item in items {
//                 print("Bulk: \(item.data?.ip ?? "") - \(item.data?.geoLocation?.country ?? "")")
//             }
//         }
//     } catch {
//         print("Error: \(error.localizedDescription)")
//     }
// }
