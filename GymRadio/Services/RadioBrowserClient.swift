//
//  RadioBrowserClient.swift
//  GymRadio
//
//  Cliente para la API de RadioBrowser (https://www.radio-browser.info)
//  Documentación: https://de1.api.radio-browser.info/
//
//  ENDPOINTS USADOS:
//  - GET /json/stations/byname/{searchterm} - Búsqueda por nombre
//  - GET /json/stations/bycountry/{country} - Búsqueda por país
//  - GET /json/stations/bytag/{tag} - Búsqueda por tag/género
//  - GET /json/stations/search - Búsqueda combinada con parámetros
//
//  La API es pública y no requiere autenticación.
//

import Foundation

/// Errores del cliente RadioBrowser
enum RadioBrowserError: LocalizedError {
    case invalidURL
    case networkError(Error)
    case decodingError(Error)
    case noResults
    case serverError(Int)
    
    var errorDescription: String? {
        switch self {
        case .invalidURL:
            return "URL inválida"
        case .networkError(let error):
            return "Error de red: \(error.localizedDescription)"
        case .decodingError(let error):
            return "Error al procesar respuesta: \(error.localizedDescription)"
        case .noResults:
            return "No se encontraron emisoras"
        case .serverError(let code):
            return "Error del servidor: \(code)"
        }
    }
}

/// Tipo de búsqueda en RadioBrowser
enum SearchType {
    case byName(String)
    case byCountry(String)
    case byTag(String)
    case combined(name: String?, country: String?, tag: String?)
}

/// Cliente para interactuar con la API de RadioBrowser
actor RadioBrowserClient {
    
    // MARK: - Properties
    
    /// Servidores de RadioBrowser disponibles (fallback)
    private let servers = [
        "https://de1.api.radio-browser.info",
        "https://nl1.api.radio-browser.info",
        "https://at1.api.radio-browser.info",
        "https://de2.api.radio-browser.info"
    ]
    
    /// Índice del servidor actual
    private var currentServerIndex = 0
    
    /// Base URL actual
    private var baseURL: String {
        servers[currentServerIndex]
    }
    
    /// Sesión URL para las peticiones
    private let session: URLSession
    
    /// Límite de resultados por búsqueda
    private let resultLimit: Int
    
    // MARK: - Singleton
    
    /// Instancia compartida del cliente
    static let shared = RadioBrowserClient()
    
    // MARK: - Initialization
    
    init(
        session: URLSession = .shared,
        resultLimit: Int = 50
    ) {
        self.session = session
        self.resultLimit = resultLimit
    }
    
    // MARK: - Server Management
    
    /// Cambia al siguiente servidor disponible
    private func switchToNextServer() {
        currentServerIndex = (currentServerIndex + 1) % servers.count
        print("📡 Cambiando a servidor: \(baseURL)")
    }
    
    // MARK: - Public Methods
    
    /// Busca emisoras según el tipo de búsqueda especificado
    /// - Parameter searchType: Tipo de búsqueda (nombre, país, tag o combinada)
    /// - Returns: Array de estaciones encontradas
    func search(_ searchType: SearchType) async throws -> [Station] {
        let url = try buildURL(for: searchType)
        return try await performRequestWithFallback(url: url)
    }
    
    /// Búsqueda rápida por texto (busca en nombre)
    /// - Parameter query: Texto a buscar
    /// - Returns: Array de estaciones encontradas
    func searchByText(_ query: String) async throws -> [Station] {
        try await search(.byName(query))
    }
    
    /// Búsqueda combinada con múltiples criterios
    /// - Parameters:
    ///   - name: Nombre parcial (opcional)
    ///   - country: País (opcional)
    ///   - tag: Tag/género (opcional)
    /// - Returns: Array de estaciones encontradas
    func searchCombined(name: String? = nil, country: String? = nil, tag: String? = nil) async throws -> [Station] {
        try await search(.combined(name: name, country: country, tag: tag))
    }
    
    /// Busca la mejor coincidencia para un nombre de emisora
    /// Útil para Siri cuando dice "Pon {emisora}"
    /// - Parameter stationName: Nombre de la emisora
    /// - Returns: La mejor coincidencia o nil
    func findBestMatch(for stationName: String) async throws -> Station? {
        let results = try await searchByText(stationName)
        
        // Primero busca coincidencia exacta (case insensitive)
        if let exact = results.first(where: { 
            $0.name.lowercased() == stationName.lowercased() 
        }) {
            return exact
        }
        
        // Si no, busca que empiece por el texto
        if let startsWith = results.first(where: { 
            $0.name.lowercased().hasPrefix(stationName.lowercased()) 
        }) {
            return startsWith
        }
        
        // Si no, devuelve el primer resultado
        return results.first
    }
    
    /// Obtiene las emisoras más populares (por votos)
    /// - Parameter limit: Número máximo de emisoras
    /// - Returns: Array de estaciones populares
    func getTopStations(limit: Int = 20) async throws -> [Station] {
        let urlString = "\(baseURL)/json/stations/topvote/\(limit)"
        guard let url = URL(string: urlString) else {
            throw RadioBrowserError.invalidURL
        }
        return try await performRequestWithFallback(url: url)
    }
    
    /// Obtiene emisoras populares de España
    /// - Parameter limit: Número máximo de emisoras
    /// - Returns: Array de estaciones españolas
    func getSpanishStations(limit: Int = 20) async throws -> [Station] {
        let urlString = "\(baseURL)/json/stations/bycountry/spain?limit=\(limit)&order=votes&reverse=true"
        guard let url = URL(string: urlString) else {
            throw RadioBrowserError.invalidURL
        }
        return try await performRequestWithFallback(url: url)
    }
    
    /// Obtiene emisoras por tag/género para entrenar
    /// - Parameter tag: Tag como "workout", "dance", "electronic", etc.
    /// - Parameter limit: Número máximo de emisoras
    /// - Returns: Array de estaciones
    func getStationsByTag(_ tag: String, limit: Int = 20) async throws -> [Station] {
        try await search(.byTag(tag))
    }
    
    /// Obtiene emisoras recomendadas para el gimnasio
    /// Combina diferentes géneros energéticos
    func getGymRecommendedStations() async throws -> [Station] {
        var allStations: [Station] = []
        
        // Intentar obtener de diferentes tags
        let gymTags = ["workout", "dance", "electronic", "pop", "rock", "hip hop"]
        
        for tag in gymTags {
            if let stations = try? await getStationsByTag(tag, limit: 10) {
                allStations.append(contentsOf: stations)
            }
            if allStations.count >= 20 { break }
        }
        
        // Eliminar duplicados y limitar
        let uniqueStations = Array(Dictionary(grouping: allStations, by: { $0.id })
            .compactMap { $0.value.first }
            .prefix(20))
        
        return uniqueStations
    }
    
    // MARK: - Private Methods
    
    /// Construye la URL para el tipo de búsqueda
    private func buildURL(for searchType: SearchType) throws -> URL {
        var urlString: String
        
        switch searchType {
        case .byName(let name):
            // Endpoint: /json/stations/byname/{searchterm}
            let encoded = name.addingPercentEncoding(withAllowedCharacters: .urlPathAllowed) ?? name
            urlString = "\(baseURL)/json/stations/byname/\(encoded)?limit=\(resultLimit)&order=votes&reverse=true"
            
        case .byCountry(let country):
            // Endpoint: /json/stations/bycountry/{country}
            let encoded = country.addingPercentEncoding(withAllowedCharacters: .urlPathAllowed) ?? country
            urlString = "\(baseURL)/json/stations/bycountry/\(encoded)?limit=\(resultLimit)&order=votes&reverse=true"
            
        case .byTag(let tag):
            // Endpoint: /json/stations/bytag/{tag}
            let encoded = tag.addingPercentEncoding(withAllowedCharacters: .urlPathAllowed) ?? tag
            urlString = "\(baseURL)/json/stations/bytag/\(encoded)?limit=\(resultLimit)&order=votes&reverse=true"
            
        case .combined(let name, let country, let tag):
            // Endpoint: /json/stations/search con query params
            var components = URLComponents(string: "\(baseURL)/json/stations/search")
            var queryItems: [URLQueryItem] = [
                URLQueryItem(name: "limit", value: "\(resultLimit)"),
                URLQueryItem(name: "order", value: "votes"),
                URLQueryItem(name: "reverse", value: "true")
            ]
            
            if let name = name, !name.isEmpty {
                queryItems.append(URLQueryItem(name: "name", value: name))
            }
            if let country = country, !country.isEmpty {
                queryItems.append(URLQueryItem(name: "country", value: country))
            }
            if let tag = tag, !tag.isEmpty {
                queryItems.append(URLQueryItem(name: "tag", value: tag))
            }
            
            components?.queryItems = queryItems
            
            guard let url = components?.url else {
                throw RadioBrowserError.invalidURL
            }
            return url
        }
        
        guard let url = URL(string: urlString) else {
            throw RadioBrowserError.invalidURL
        }
        
        return url
    }
    
    /// Realiza la petición HTTP y decodifica la respuesta
    private func performRequest(url: URL) async throws -> [Station] {
        var request = URLRequest(url: url)
        request.httpMethod = "GET"
        request.setValue("application/json", forHTTPHeaderField: "Accept")
        request.setValue("GymRadio/1.0", forHTTPHeaderField: "User-Agent")
        request.timeoutInterval = 10 // Timeout más corto para fallback rápido
        
        do {
            let (data, response) = try await session.data(for: request)
            
            guard let httpResponse = response as? HTTPURLResponse else {
                throw RadioBrowserError.networkError(URLError(.badServerResponse))
            }
            
            guard (200...299).contains(httpResponse.statusCode) else {
                throw RadioBrowserError.serverError(httpResponse.statusCode)
            }
            
            let decoder = JSONDecoder()
            let stations = try decoder.decode([Station].self, from: data)
            
            // Filtrar estaciones sin URL válida
            let validStations = stations.filter { !$0.streamUrl.isEmpty }
            
            return validStations
            
        } catch let error as RadioBrowserError {
            throw error
        } catch let error as DecodingError {
            throw RadioBrowserError.decodingError(error)
        } catch {
            throw RadioBrowserError.networkError(error)
        }
    }
    
    /// Realiza petición con fallback a otros servidores si falla
    private func performRequestWithFallback(url: URL) async throws -> [Station] {
        var lastError: Error = RadioBrowserError.networkError(URLError(.unknown))
        
        // Intentar con cada servidor
        for serverIndex in 0..<servers.count {
            // Reconstruir URL con el servidor actual
            let currentServer = servers[(currentServerIndex + serverIndex) % servers.count]
            
            guard var urlComponents = URLComponents(url: url, resolvingAgainstBaseURL: false),
                  urlComponents.host != nil else {
                continue
            }
            
            // Cambiar el host al servidor actual
            if let newURL = URL(string: currentServer),
               let newHost = URLComponents(url: newURL, resolvingAgainstBaseURL: false)?.host {
                urlComponents.host = newHost
            }
            
            guard let newURL = urlComponents.url else { continue }
            
            do {
                print("📡 Intentando servidor: \(currentServer)")
                let result = try await performRequest(url: newURL)
                // Si funciona, actualizar el servidor preferido
                currentServerIndex = (currentServerIndex + serverIndex) % servers.count
                return result
            } catch {
                print("❌ Servidor falló: \(currentServer) - \(error.localizedDescription)")
                lastError = error
                continue
            }
        }
        
        throw lastError
    }
}
