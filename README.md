# IPWho ([ipwho.org](https://www.ipwho.org)) Swift SDK

[![Swift](https://img.shields.io/badge/swift-5.9+-F05138.svg)](https://swift.org/) [![license](https://img.shields.io/badge/license-MIT-green.svg)](https://github.com/lavrox/SDK-IPWho-IP-Geolocation-Swift/blob/main/LICENSE)

Official Swift client for the [IPWho](https://www.ipwho.org) IP Geolocation API. One call returns the **full** payload: geolocation, timezone, flag, currency, connection (ASN/ISP), security, and user-agent when present.

SPM uses the GitHub repo URL (no extra registry).

- Website: [https://www.ipwho.org](https://www.ipwho.org)
- API docs: [https://www.ipwho.org/docs](https://www.ipwho.org/docs)
- Get an API key: [https://www.ipwho.org/free-plan](https://www.ipwho.org/free-plan) (free [Lavrox](https://lavrox.com) account)
- Live API: [https://api.ipwho.org](https://api.ipwho.org)
- Source: [https://github.com/lavrox/SDK-IPWho-IP-Geolocation-Swift](https://github.com/lavrox/SDK-IPWho-IP-Geolocation-Swift)

## API key

Open a free [Lavrox](https://lavrox.com) account to get an API key for [IPWho](https://www.ipwho.org). Create your key at [ipwho.org/free-plan](https://www.ipwho.org/free-plan) — no credit card required.

## Installation

Xcode: **File → Add Package Dependencies…**

```
https://github.com/lavrox/SDK-IPWho-IP-Geolocation-Swift
```

```swift
.package(url: "https://github.com/lavrox/SDK-IPWho-IP-Geolocation-Swift.git", from: "2.0.0")
```

Swift 5.9+ on Apple platforms (iOS 15, macOS 12, tvOS 15, watchOS 8 or later) and Linux. No third-party dependencies. Client: `IPWhoClient`. Product: `IPWho`.

## Quick Start

```swift
import Foundation
import IPWho

let client = IPWhoClient(apiKey: ProcessInfo.processInfo.environment["IPWHO_API_KEY"] ?? "")

let resp = try await client.lookup(ip: "8.8.8.8")           // GET /ip/{ip}
let me = try await client.me()                              // GET /me
let bulk = try await client.bulk(ips: ["8.8.8.8", "1.1.1.1"])
```

```
IpGeoResponse
├── success
├── message
└── data: GeoData?
    ├── ip
    ├── geoLocation
    ├── timezone
    ├── flag
    ├── currency
    ├── connection
    ├── security
    └── userAgent
```

`BulkResponse.data?.responseArray` keeps the server's row order and duplicate rows. Check each row's `success`, `message`, and optional machine-readable `error`. Flat failures can include `data?.ip`. Legacy rows may have nil `data`.

The client sends your API key in the `Authorization` header, so it isn't part of the request URL.

## Reading the full response (8.8.8.8)

Live [IPWho](https://www.ipwho.org) values: United States, ASN 15169, America/Chicago, dial code +1.

```swift
let data = try await client.lookup(ip: "8.8.8.8").data
print(data?.ip ?? "") // 8.8.8.8

let geo = data?.geoLocation
print(geo?.country ?? "")       // United States
print(geo?.countryCode ?? "")   // US
print(geo?.continent ?? "")
print(geo?.continentCode ?? "")
print(geo?.capital ?? "")
print(geo?.region ?? "")
print(geo?.regionCode ?? "")
print(geo?.city ?? "")
print(geo?.postalCode ?? "")
print(geo?.dialCode ?? "")      // +1
print(geo?.isInEu as Any)
print(geo?.latitude as Any)
print(geo?.longitude as Any)
print(geo?.accuracyRadius as Any)

let tz = data?.timezone
print(tz?.timeZone ?? "") // America/Chicago
print(tz?.abbr ?? "")
print(tz?.offset as Any)
print(tz?.isDst as Any)
print(tz?.utc ?? "")
print(tz?.currentTime ?? "")

print(data?.flag?.flagIcon ?? "")    // 🇺🇸
print(data?.flag?.flagUnicode ?? "")

print(data?.currency?.code ?? "")
print(data?.currency?.namePlural ?? "") // US dollars

let conn = data?.connection
print(conn?.asnNumber as Any)      // 15169
print(conn?.asnOrg ?? "")          // Google LLC
print(conn?.isp ?? "")
print(conn?.org ?? "")
print(conn?.domain ?? "")
print(conn?.connectionType ?? "")  // Corporate

print(data?.security?.isVpn as Any)
print(data?.security?.isTor as Any)
print(data?.security?.isThreat ?? "")

print(data?.userAgent?.browser?.name ?? "")

let me = try await client.me()
print(me.data?.ip ?? "")

let bulk = try await client.bulk(ips: ["8.8.8.8", "1.1.1.1"])
for row in bulk.data?.responseArray ?? [] {
    print(row.data?.ip ?? "", row.success ? row.data?.geoLocation?.country ?? "" : row.message ?? "")
}
```

`lookup` / `me` take `format: ResponseFormat = .json` and optional `fields`. Successful CSV and XML payloads are returned as raw text in `data?.ip`. If the server returns a JSON envelope, the SDK decodes it normally and throws on API failure.

## API Reference

### `IPWhoClient(apiKey:baseURL:session:)`

The default base URL is `https://api.ipwho.org`. A custom `baseURL` can include a path prefix and routing query items. The SDK owns the `apiKey`, `format`, and `get` query names and sends authentication as `Authorization: Bearer <key>`. Use a gateway that accepts or forwards that header.

### Errors

`IPWhoError`: `networkError`, `httpError`, `apiError`, `rateLimitExceeded`, `notFound`, `decodingError`, `invalidResponse`.

## Type Definitions

```swift
public struct GeoLocation {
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
}
```

Also `Timezone`, `Flag`, `Currency`, `Connection`, `Security`, `UserAgent` (browser/engine/os/device/cpu). `GeoLocation` accepts both camelCase API keys and the published snake_case keys for `continentCode`, `countryCode`, and `regionCode`. When both spellings are present, the camelCase value takes precedence, including null. Encoding retains the published snake_case keys. Bulk rows encode under `data` and decode from either flat or nested payloads.

## Troubleshooting

- Key: [https://www.ipwho.org](https://www.ipwho.org).
- HTTP 403: your key or plan doesn't allow the request, or it was blocked before reaching the API because of its `User-Agent`. The SDK sends `ipwho-swift-sdk/2.0.0`.
- Optionals: city and user-agent are often nil on anycast IPs.

## Testing

```bash
swift test
```

These tests need no API key and no network: a stub answers the requests. For a live check, which uses lookups from your quota:

```bash
IPWHO_API_KEY=your_key swift run Check
```

The live check is `Examples/Check/test_main.swift`.

## Changelog

### v2.0.0

- Authentication moved from the `apiKey` query parameter to the `Authorization: Bearer <key>` header. Before upgrading a custom gateway from 1.x, configure it to accept or forward the Bearer header. Use `from: "1.0.1"` while the gateway still requires query authentication.
- Fixed flat bulk rows, the three geographic code fields, lookup field filters that omit `ip`, and the Linux build on Swift 5.9 and 5.10. Bulk error codes are available through `IpGeoResponse.error`.
- Existing `GeoLocation` caches and nested bulk payloads remain readable. For code that matched the complete text of API errors, account for API-provided details and credential redaction.

### v1.0.0

- `lookup`, `me`, `bulk` matching [https://api.ipwho.org](https://api.ipwho.org)

## License

MIT License — see [LICENSE](LICENSE).

## Support

- Documentation: [https://www.ipwho.org/docs](https://www.ipwho.org/docs)
- Contact: [https://www.ipwho.org/contact](https://www.ipwho.org/contact)
- GitHub Issues: [https://github.com/lavrox/SDK-IPWho-IP-Geolocation-Swift/issues](https://github.com/lavrox/SDK-IPWho-IP-Geolocation-Swift/issues)
- Website: [https://www.ipwho.org](https://www.ipwho.org)

---

[IPWho](https://www.ipwho.org) — a [Lavrox](https://lavrox.com) network API.

[Lavrox](https://lavrox.com) — Independent API infrastructure. Lower latency, lower cost.
