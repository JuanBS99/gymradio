//
//  Station.swift
//  GymRadio
//
//  Modelo de estación de radio.
//  Compatible con RadioBrowser API y persistencia local.
//

import Foundation

/// Modelo que representa una estación de radio
struct Station: Identifiable, Codable, Equatable, Hashable {
    /// ID único de la estación (UUID de RadioBrowser)
    let id: String
    
    /// Nombre de la estación
    let name: String
    
    /// País de origen
    let country: String
    
    /// Tags/géneros separados por coma
    let tags: String
    
    /// URL del favicon (opcional)
    let favicon: String?
    
    /// URL del stream de audio
    let streamUrl: String
    
    /// URL alternativas para fallback (si RadioBrowser devuelve varias)
    var alternativeUrls: [String]?
    
    // MARK: - Computed Properties
    
    /// URL del stream como URL object
    var streamURL: URL? {
        URL(string: streamUrl)
    }
    
    /// URL del favicon como URL object
    var faviconURL: URL? {
        guard let favicon = favicon, !favicon.isEmpty else { return nil }
        return URL(string: favicon)
    }
    
    /// Tags como array
    var tagsArray: [String] {
        tags.split(separator: ",").map { $0.trimmingCharacters(in: .whitespaces) }
    }
    
    // MARK: - Equatable
    
    static func == (lhs: Station, rhs: Station) -> Bool {
        lhs.id == rhs.id
    }
    
    // MARK: - Hashable
    
    func hash(into hasher: inout Hasher) {
        hasher.combine(id)
    }
}

// MARK: - CodingKeys para mapear desde RadioBrowser API

extension Station {
    enum CodingKeys: String, CodingKey {
        case id = "stationuuid"
        case name
        case country
        case tags
        case favicon
        case streamUrl = "url_resolved" // RadioBrowser usa url_resolved para la URL final
    }
    
    /// Inicializador custom para manejar campos opcionales de la API
    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        
        id = try container.decode(String.self, forKey: .id)
        name = try container.decodeIfPresent(String.self, forKey: .name) ?? "Sin nombre"
        country = try container.decodeIfPresent(String.self, forKey: .country) ?? ""
        tags = try container.decodeIfPresent(String.self, forKey: .tags) ?? ""
        favicon = try container.decodeIfPresent(String.self, forKey: .favicon)
        streamUrl = try container.decodeIfPresent(String.self, forKey: .streamUrl) ?? ""
        alternativeUrls = nil
    }
}

// MARK: - Ejemplo / Preview

extension Station {
    /// Estación de ejemplo para previews y testing
    static let example = Station(
        id: "example-123",
        name: "Radio Ejemplo FM",
        country: "España",
        tags: "pop,rock,hits",
        favicon: nil,
        streamUrl: "https://example.com/stream",
        alternativeUrls: nil
    )
    
    /// Estación vacía/placeholder
    static let empty = Station(
        id: "",
        name: "Sin emisora",
        country: "",
        tags: "",
        favicon: nil,
        streamUrl: "",
        alternativeUrls: nil
    )
}
