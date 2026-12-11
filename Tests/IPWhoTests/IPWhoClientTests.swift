// A URLProtocol stub answers every request with a recorded API response,
// so these tests need no API key and no network access.

import XCTest
import Foundation
#if canImport(FoundationNetworking)
import FoundationNetworking
#endif
import IPWho

private let testKey = "sk.test_secret_value"

private final class StubProtocol: URLProtocol {
    // Tests run one at a time, so plain shared state is enough.
    static var status = 200
    static var body = Data()
    static var contentType = "application/json"
    static var requests: [URLRequest] = []
    static var requestStarted: (() -> Void)?
    static var requestStopped: (() -> Void)?

    override class func canInit(with request: URLRequest) -> Bool { true }
    override class func canonicalRequest(for request: URLRequest) -> URLRequest { request }

    override func startLoading() {
        StubProtocol.requests.append(request)
        if let requestStarted = StubProtocol.requestStarted {
            requestStarted()
            return
        }
        let response = HTTPURLResponse(
            url: request.url!, statusCode: StubProtocol.status, httpVersion: "HTTP/1.1",
            headerFields: ["Content-Type": StubProtocol.contentType])!
        client?.urlProtocol(self, didReceive: response, cacheStoragePolicy: .notAllowed)
        client?.urlProtocol(self, didLoad: StubProtocol.body)
        client?.urlProtocolDidFinishLoading(self)
    }

    override func stopLoading() {
        StubProtocol.requestStopped?()
    }
}

final class IPWhoClientTests: XCTestCase {
    private var client: IPWhoClient!

    override func setUpWithError() throws {
        let configuration = URLSessionConfiguration.ephemeral
        configuration.protocolClasses = [StubProtocol.self]
        client = IPWhoClient(apiKey: testKey, session: URLSession(configuration: configuration))
        StubProtocol.requests = []
        try reply(200, fixture: "lookup")
    }

    private func reply(_ status: Int, _ body: String, contentType: String = "application/json") {
        StubProtocol.status = status
        StubProtocol.contentType = contentType
        StubProtocol.body = Data(body.utf8)
    }

    private func reply(_ status: Int, fixture name: String) throws {
        let url = URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent()
            .deletingLastPathComponent()
            .appendingPathComponent("Fixtures/\(name).json")
        StubProtocol.status = status
        StubProtocol.contentType = "application/json"
        StubProtocol.body = try Data(contentsOf: url)
    }

    func testKeyIsInTheHeaderAndNeverInTheURL() async throws {
        _ = try await client.lookup(ip: "8.8.8.8")
        _ = try await client.me()
        try reply(200, fixture: "bulk")
        _ = try await client.bulk(ips: ["8.8.8.8", "1.1.1.1"])

        XCTAssertEqual(StubProtocol.requests.count, 3)
        for request in StubProtocol.requests {
            XCTAssertEqual(request.value(forHTTPHeaderField: "Authorization"), "Bearer \(testKey)")
            XCTAssertEqual(request.value(forHTTPHeaderField: "User-Agent"), "ipwho-swift-sdk/2.0.0")
            let url = request.url!.absoluteString
            XCTAssertFalse(url.contains(testKey), url)
            XCTAssertFalse(url.lowercased().contains("apikey"), url)
            XCTAssertNil(request.url!.query)
        }
    }

    func testKeyWithSurroundingWhitespaceIsTrimmed() async throws {
        let configuration = URLSessionConfiguration.ephemeral
        configuration.protocolClasses = [StubProtocol.self]
        let padded = IPWhoClient(apiKey: "  \(testKey)\n", session: URLSession(configuration: configuration))
        _ = try await padded.lookup(ip: "8.8.8.8")
        XCTAssertEqual(StubProtocol.requests[0].value(forHTTPHeaderField: "Authorization"), "Bearer \(testKey)")
    }

    func testLookupMapsEveryGeoLocationCode() async throws {
        let data = try await client.lookup(ip: "8.8.8.8").data
        XCTAssertEqual(data?.ip, "8.8.8.8")
        XCTAssertEqual(data?.geoLocation?.country, "United States")
        XCTAssertEqual(data?.geoLocation?.countryCode, "US")
        XCTAssertEqual(data?.geoLocation?.continentCode, "NA")
        XCTAssertEqual(data?.geoLocation?.dialCode, "+1")
        XCTAssertEqual(data?.connection?.asnNumber, 15169)
        XCTAssertEqual(data?.timezone?.timeZone, "America/Chicago")
        XCTAssertEqual(data?.currency?.code, "USD")
    }

    func testRegionCodeIsDecoded() async throws {
        reply(200, #"{"success":true,"data":{"ip":"203.0.113.1","geoLocation":{"region":"Victoria","regionCode":"VIC"}}}"#)
        let data = try await client.lookup(ip: "203.0.113.1").data
        XCTAssertEqual(data?.geoLocation?.regionCode, "VIC")
    }

    func testLookupAcceptsANullCurrency() async throws {
        try reply(200, fixture: "lookup-null-currency")
        let data = try await client.lookup(ip: "1.1.1.1").data
        XCTAssertEqual(data?.ip, "1.1.1.1")
        XCTAssertNil(data?.currency)
    }

    func testBulkReturnsTheDataForEveryAddress() async throws {
        try reply(200, fixture: "bulk")
        let response = try await client.bulk(ips: ["8.8.8.8", "1.1.1.1", "192.168.0.1", "9.9.9.9"])
        let rows = try XCTUnwrap(response.data?.responseArray)
        XCTAssertEqual(rows.map { $0.data?.ip ?? "" }, ["8.8.8.8", "1.1.1.1", "192.168.0.1", "9.9.9.9"])

        XCTAssertTrue(rows[0].success)
        XCTAssertEqual(rows[0].data?.geoLocation?.country, "United States")
        XCTAssertEqual(rows[0].data?.geoLocation?.countryCode, "US")
        XCTAssertEqual(rows[0].data?.connection?.asnNumber, 15169)

        XCTAssertTrue(rows[1].success)
        XCTAssertNil(rows[1].data?.currency)

        XCTAssertFalse(rows[2].success)
        XCTAssertNil(rows[2].data?.geoLocation)
        XCTAssertEqual(rows[2].message, "Reserved range/Invalid IP address")

        XCTAssertFalse(rows[3].success)
        XCTAssertEqual(rows[3].message?.contains("quota"), true)
        XCTAssertEqual(rows[3].error, "rate_limit_exceeded")
    }

    func testBulkResponseSurvivesEncodingAndDecoding() async throws {
        try reply(200, fixture: "bulk")
        let response = try await client.bulk(ips: ["8.8.8.8"])
        let copy = try JSONDecoder().decode(BulkResponse.self, from: JSONEncoder().encode(response))
        XCTAssertEqual(copy.data?.responseArray?.first?.data?.geoLocation?.countryCode, "US")
    }

    func testAFieldsFilterWithoutIPStillDecodes() async throws {
        reply(200, #"{"success":true,"data":{"geoLocation":{"country":"United States"}}}"#)
        let data = try await client.lookup(ip: "8.8.8.8", fields: "geoLocation").data
        XCTAssertEqual(data?.geoLocation?.country, "United States")
        XCTAssertEqual(data?.ip, "")
        XCTAssertEqual(StubProtocol.requests[0].url?.query, "get=geoLocation")
    }

    func testHTTPErrors() async throws {
        reply(404, #"{"success":false,"message":"Reserved range/Invalid IP address"}"#)
        await assertThrows { error in
            if case .notFound = error { return true }
            return false
        }
        reply(429, #"{"error":"rate_limit_exceeded"}"#)
        await assertThrows { error in
            if case .rateLimitExceeded = error { return true }
            return false
        }
        reply(401, #"{"error":"invalid_api_key"}"#)
        await assertThrows { error in
            if case .httpError(let status, let message) = error { return status == 401 && message == "invalid_api_key" }
            return false
        }
    }

    func testPublishedGeoLocationEncodingAndBothDecodingSpellings() throws {
        let legacy = #"{"continent_code":"EU","country_code":"GB","region_code":"ENG"}"#
        let decoded = try JSONDecoder().decode(GeoLocation.self, from: Data(legacy.utf8))
        XCTAssertEqual(decoded.continentCode, "EU")
        XCTAssertEqual(decoded.countryCode, "GB")
        XCTAssertEqual(decoded.regionCode, "ENG")

        let value = GeoLocation(continentCode: "EU", countryCode: "GB", regionCode: "ENG")
        let object = try XCTUnwrap(JSONSerialization.jsonObject(with: JSONEncoder().encode(value)) as? [String: String])
        XCTAssertEqual(object, ["continent_code": "EU", "country_code": "GB", "region_code": "ENG"])

        let mixed = #"{"continentCode":"NA","continent_code":"EU","countryCode":"US","country_code":"GB","regionCode":null,"region_code":"ENG"}"#
        let wire = try JSONDecoder().decode(GeoLocation.self, from: Data(mixed.utf8))
        XCTAssertEqual(wire.continentCode, "NA")
        XCTAssertEqual(wire.countryCode, "US")
        XCTAssertNil(wire.regionCode)
    }

    func testLegacyBulkNilDataAndFlatErrorCodeRoundTrip() throws {
        let payload = #"{"success":true,"data":{"responseArray":[{"success":false,"message":"Legacy missing data"},{"success":false,"data":null,"message":"Legacy null data"},{"success":false,"ip":"203.0.113.1","message":"Try again later","error":"rate_limit_exceeded"},{"success":true,"data":{"ip":"203.0.113.1","geoLocation":{"country_code":"US"}}}]}}"#
        let decoder = JSONDecoder()
        let result = try decoder.decode(BulkResponse.self, from: Data(payload.utf8))
        let rows = try XCTUnwrap(result.data?.responseArray)
        XCTAssertNil(rows[0].data)
        XCTAssertNil(rows[1].data)
        XCTAssertEqual(rows[2].data?.ip, "203.0.113.1")
        XCTAssertEqual(rows[3].data?.ip, "203.0.113.1")
        XCTAssertEqual(rows[3].data?.geoLocation?.countryCode, "US")

        let encoded = try JSONEncoder().encode(result)
        let object = try XCTUnwrap(JSONSerialization.jsonObject(with: encoded) as? [String: Any])
        let bulkData = try XCTUnwrap(object["data"] as? [String: Any])
        let encodedRows = try XCTUnwrap(bulkData["responseArray"] as? [[String: Any]])
        XCTAssertEqual(encodedRows[2]["error"] as? String, "rate_limit_exceeded")
        XCTAssertNil(encodedRows[2]["ip"])
        let copy = try decoder.decode(BulkResponse.self, from: encoded)
        XCTAssertNil(copy.data?.responseArray?[0].data)
    }

    func testGatewayPreservesRoutingAndUsesSDKRequestOptions() async throws {
        let configuration = URLSessionConfiguration.ephemeral
        configuration.protocolClasses = [StubProtocol.self]
        let base = try XCTUnwrap(URL(string: "https://gateway.invalid/v1/proxy?tenant=a%2Bb&tenant=secondary&apiKey=old&format=xml&get=old"))
        let gateway = IPWhoClient(apiKey: testKey, baseURL: base, session: URLSession(configuration: configuration))
        _ = try await gateway.lookup(ip: "2001:db8::1", fields: "geoLocation")
        let request = try XCTUnwrap(StubProtocol.requests.first)
        let components = try XCTUnwrap(URLComponents(url: XCTUnwrap(request.url), resolvingAgainstBaseURL: false))
        XCTAssertEqual(components.path, "/v1/proxy/ip/2001:db8::1")
        XCTAssertEqual(components.percentEncodedQuery, "tenant=a%2Bb&tenant=secondary&get=geoLocation")
        XCTAssertEqual(request.value(forHTTPHeaderField: "Authorization"), "Bearer \(testKey)")
    }

    func testEchoedCredentialIsRedactedFromAPIErrors() async {
        reply(401, #"{"error":"invalid_api_key","message":"Rejected \#(testKey)"}"#)
        await assertThrows { error in
            if case .httpError(401, let message) = error { return message == "Rejected [REDACTED]" }
            return false
        }
        reply(200, #"{"success":false,"message":"Rejected \#(testKey)"}"#)
        await assertThrows { error in
            if case .apiError(let message) = error { return message == "Rejected [REDACTED]" }
            return false
        }
    }

    func testAPIErrorCodeWithoutMessage() async throws {
        reply(200, #"{"success":false,"error":"quota_exhausted"}"#)
        await assertThrows { error in
            if case .apiError(let message) = error { return message == "quota_exhausted" }
            return false
        }
        do {
            _ = try await client.bulk(ips: ["203.0.113.1"])
            XCTFail("Expected a bulk API error")
        } catch IPWhoError.apiError(let message) {
            XCTAssertEqual(message, "quota_exhausted")
        }
    }

    func testTextFormatsRejectJSONFailureEnvelopes() async throws {
        reply(200, #"{"success":false,"message":"Rejected \#(testKey)"}"#)
        do {
            let response = try await client.lookup(ip: "203.0.113.1", format: .csv)
            XCTFail("Expected a CSV lookup to throw an API error, got success=\(response.success)")
        } catch IPWhoError.apiError(let message) {
            XCTAssertEqual(message, "Rejected [REDACTED]")
        }

        reply(200, #"{"success":false,"error":"rate_limit_exceeded"}"#, contentType: "text/xml")
        do {
            let response = try await client.me(format: .xml)
            XCTFail("Expected an XML self lookup to throw an API error, got success=\(response.success)")
        } catch IPWhoError.apiError(let message) {
            XCTAssertEqual(message, "rate_limit_exceeded")
        }
    }

    func testTextFormatsDecodeSuccessfulJSONFallback() async throws {
        let body = #"{"success":true,"data":{"ip":"203.0.113.1","geoLocation":{"countryCode":"US"}}}"#
        for format in [ResponseFormat.csv, .xml] {
            reply(200, body)
            let response = try await client.me(format: format)
            XCTAssertTrue(response.success)
            XCTAssertEqual(response.data?.ip, "203.0.113.1")
            XCTAssertEqual(response.data?.geoLocation?.countryCode, "US")
        }
    }

    func testTextFormatsPreserveSuccessfulRawOutput() async throws {
        let csv = "ip,country\r\n203.0.113.1,US\r\n"
        reply(200, csv, contentType: "text/csv")
        let csvResponse = try await client.lookup(ip: "203.0.113.1", format: .csv)
        XCTAssertTrue(csvResponse.success)
        XCTAssertEqual(csvResponse.data?.ip, csv)

        let xml = "<?xml version=\"1.0\"?><response><ip>203.0.113.1</ip></response>\n"
        reply(200, xml)
        let xmlResponse = try await client.me(format: .xml)
        XCTAssertTrue(xmlResponse.success)
        XCTAssertEqual(xmlResponse.data?.ip, xml)

        reply(200, "42", contentType: "text/csv")
        let singleCell = try await client.me(format: .csv)
        XCTAssertEqual(singleCell.data?.ip, "42")
    }

    func testTextFormatsRejectInvalidJSONEnvelope() async throws {
        reply(200, #"{"success":"false","message":"Unexpected type"}"#)
        do {
            let response = try await client.me(format: .xml)
            XCTFail("Expected a decoding error, got success=\(response.success)")
        } catch IPWhoError.decodingError {}
    }

    func testMalformedTextResponseFails() async throws {
        StubProtocol.body = Data([0xff])
        do {
            _ = try await client.me(format: .csv)
            XCTFail("Expected an invalid response")
        } catch IPWhoError.invalidResponse {}
    }


    func testEchoedCredentialIsRedactedFromBulkRows() async throws {
        reply(200, #"{"success":true,"data":{"responseArray":[{"success":false,"ip":"203.0.113.1","message":"Rejected \#(testKey)","error":"bad_key:\#(testKey)"}]}}"#)
        let result = try await client.bulk(ips: ["203.0.113.1"])
        let row = try XCTUnwrap(result.data?.responseArray?.first)
        XCTAssertEqual(row.message, "Rejected [REDACTED]")
        XCTAssertEqual(row.error, "bad_key:[REDACTED]")
    }

    func testCancellationStopsTheUnderlyingRequest() async {
        let configuration = URLSessionConfiguration.ephemeral
        configuration.protocolClasses = [StubProtocol.self]
        let session = URLSession(configuration: configuration)
        let client = IPWhoClient(apiKey: testKey, session: session)
        let started = expectation(description: "Started loading")
        let stopped = expectation(description: "Stopped loading")
        let completed = expectation(description: "Async call returned cancellation")
        StubProtocol.requestStarted = { started.fulfill() }
        StubProtocol.requestStopped = { stopped.fulfill() }
        defer {
            session.invalidateAndCancel()
            StubProtocol.requestStarted = nil
            StubProtocol.requestStopped = nil
        }

        let task = Task {
            defer { completed.fulfill() }
            do {
                _ = try await client.me()
                XCTFail("Expected cancellation")
            } catch let error as URLError {
                XCTAssertEqual(error.code, .cancelled)
            } catch {
                XCTAssertTrue(error is CancellationError, "Unexpected error: \(error)")
            }
        }
        await fulfillment(of: [started], timeout: 3)
        task.cancel()
        await fulfillment(of: [stopped, completed], timeout: 3)
    }

    private func assertThrows(
        _ matches: (IPWhoError) -> Bool, file: StaticString = #filePath, line: UInt = #line
    ) async {
        do {
            _ = try await client.lookup(ip: "8.8.8.8")
            XCTFail("Expected an error", file: file, line: line)
        } catch let error as IPWhoError {
            XCTAssertTrue(matches(error), "\(error)", file: file, line: line)
            XCTAssertFalse("\(error)".contains(testKey), file: file, line: line)
        } catch {
            XCTFail("Unexpected error: \(error)", file: file, line: line)
        }
    }
}
