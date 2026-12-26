import Foundation

struct VlessConfig: Identifiable, Codable {
    var id = UUID()
    var remark: String
    var uuid: String
    var address: String
    var port: Int
    var network: String
    var security: String
    var sni: String
    var path: String
    var host: String
    var rawURI: String
}

enum ConfigParserError: Error, LocalizedError {
    case invalidScheme
    case invalidURL
    case missingUUID
    case missingHost
    
    var errorDescription: String? {
        switch self {
        case .invalidScheme: return "الرابط لازم يبدأ بـ vless://"
        case .invalidURL: return "صيغة الرابط غير صحيحة"
        case .missingUUID: return "الـ UUID مش موجود في الرابط"
        case .missingHost: return "عنوان السيرفر مش موجود"
        }
    }
}

struct ConfigParser {
    static func parseVless(_ uri: String) throws -> VlessConfig {
        let trimmed = uri.trimmingCharacters(in: .whitespacesAndNewlines)
        guard trimmed.lowercased().hasPrefix("vless://") else {
            throw ConfigParserError.invalidScheme
        }
        
        guard let components = URLComponents(string: trimmed) else {
            throw ConfigParserError.invalidURL
        }
        
        guard let uuid = components.user, !uuid.isEmpty else {
            throw ConfigParserError.missingUUID
        }
        
        guard let host = components.host, !host.isEmpty else {
            throw ConfigParserError.missingHost
        }
        
        let port = components.port ?? 443
        let queryItems = components.queryItems ?? []
        
        func queryValue(_ name: String, default def: String = "") -> String {
            queryItems.first(where: { $0.name.lowercased() == name.lowercased() })?.value ?? def
        }
        
        let network = queryValue("type", default: "tcp")
        let security = queryValue("security", default: "none")
        let sni = queryValue("sni", default: host)
        let path = queryValue("path", default: "/")
        let headerHost = queryValue("host", default: host)
        let remark = (components.fragment ?? "VLESS Server").removingPercentEncoding ?? "VLESS Server"
        
        return VlessConfig(
            remark: remark,
            uuid: uuid,
            address: host,
            port: port,
            network: network,
            security: security,
            sni: sni,
            path: path,
            host: headerHost,
            rawURI: trimmed
        )
    }
    
    static func toXrayJSON(_ config: VlessConfig) -> String {
        let jsonObject: [String: Any] = [
            "log": ["loglevel": "warning"],
            "inbounds": [
                [
                    "port": 10808,
                    "listen": "127.0.0.1",
                    "protocol": "socks",
                    "settings": ["udp": true]
                ]
            ],
            "outbounds": [
                [
                    "protocol": "vless",
                    "settings": [
                        "vnext": [
                            [
                                "address": config.address,
                                "port": config.port,
                                "users": [
                                    [
                                        "id": config.uuid,
                                        "encryption": "none"
                                    ]
                                ]
                            ]
                        ]
                    ],
                    "streamSettings": [
                        "network": config.network,
                        "security": config.security,
                        "tlsSettings": [
                            "serverName": config.sni
                        ],
                        "wsSettings": [
                            "path": config.path,
                            "headers": [
                                "Host": config.host
                            ]
                        ]
                    ]
                ]
            ]
        ]
        
        guard let data = try? JSONSerialization.data(withJSONObject: jsonObject, options: .prettyPrinted),
              let jsonString = String(data: data, encoding: .utf8) else {
            return "{}"
        }
        return jsonString
    }
}
