//
//  StationStorage.swift
//  GymRadio
//
//  Gestiona la persistencia local de emisoras:
//  - gymFavorites[6]: Favoritos del modo Gym
//  - favorites: Lista general de favoritos
//  - recentStations: Historial de emisoras reproducidas
//  - lastPlayedStation: Última emisora para reanudar
//  - autoplayLast: Si debe reproducir automáticamente al abrir
//

import Foundation

/// Gestor de persistencia para emisoras
final class StationStorage: ObservableObject {
    
    // MARK: - Keys
    
    private enum Keys {
        static let gymFavorites = "gymFavorites"
        static let favorites = "favorites"
        static let recentStations = "recentStations"
        static let lastPlayedStation = "lastPlayedStation"
        static let autoplayLast = "autoplayLast"
    }
    
    // MARK: - Properties
    
    private let defaults: UserDefaults
    private let encoder = JSONEncoder()
    private let decoder = JSONDecoder()
    
    /// Máximo de emisoras en historial reciente
    private let maxRecentStations = 20
    
    /// Número de slots en modo Gym
    static let gymSlotsCount = 6
    
    // MARK: - Published Properties
    
    /// 6 favoritos del modo Gym (pueden ser nil si no están asignados)
    @Published var gymFavorites: [Station?] {
        didSet { saveGymFavorites() }
    }
    
    /// Lista general de favoritos
    @Published var favorites: [Station] {
        didSet { saveFavorites() }
    }
    
    /// Historial de emisoras recientes
    @Published var recentStations: [Station] {
        didSet { saveRecentStations() }
    }
    
    /// Última emisora reproducida
    @Published var lastPlayedStation: Station? {
        didSet { saveLastPlayedStation() }
    }
    
    /// Autoplay al abrir la app
    @Published var autoplayLast: Bool {
        didSet { defaults.set(autoplayLast, forKey: Keys.autoplayLast) }
    }
    
    // MARK: - Singleton
    
    static let shared = StationStorage()
    
    // MARK: - Initialization
    
    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        
        // Cargar gymFavorites
        var loadedGymFavorites: [Station?]
        if let data = defaults.data(forKey: Keys.gymFavorites),
           let decoded = try? decoder.decode([Station?].self, from: data) {
            loadedGymFavorites = decoded
        } else {
            loadedGymFavorites = Array(repeating: nil, count: StationStorage.gymSlotsCount)
        }
        
        // Asegurar que siempre hay 6 slots
        while loadedGymFavorites.count < StationStorage.gymSlotsCount {
            loadedGymFavorites.append(nil)
        }
        self.gymFavorites = loadedGymFavorites
        
        // Cargar favorites
        if let data = defaults.data(forKey: Keys.favorites),
           let decoded = try? decoder.decode([Station].self, from: data) {
            self.favorites = decoded
        } else {
            self.favorites = []
        }
        
        // Cargar recentStations
        if let data = defaults.data(forKey: Keys.recentStations),
           let decoded = try? decoder.decode([Station].self, from: data) {
            self.recentStations = decoded
        } else {
            self.recentStations = []
        }
        
        // Cargar lastPlayedStation
        if let data = defaults.data(forKey: Keys.lastPlayedStation),
           let decoded = try? decoder.decode(Station.self, from: data) {
            self.lastPlayedStation = decoded
        } else {
            self.lastPlayedStation = nil
        }
        
        // Cargar autoplayLast (true por defecto)
        if defaults.object(forKey: Keys.autoplayLast) != nil {
            self.autoplayLast = defaults.bool(forKey: Keys.autoplayLast)
        } else {
            self.autoplayLast = true
        }
    }
    
    // MARK: - Gym Favorites Methods
    
    /// Asigna una emisora a un slot del modo Gym (1-6)
    /// - Parameters:
    ///   - station: Emisora a asignar
    ///   - slot: Número de slot (1-6)
    func setGymFavorite(_ station: Station, slot: Int) {
        guard slot >= 1 && slot <= StationStorage.gymSlotsCount else { return }
        gymFavorites[slot - 1] = station
    }
    
    /// Obtiene la emisora de un slot del modo Gym (1-6)
    /// - Parameter slot: Número de slot (1-6)
    /// - Returns: Emisora o nil si el slot está vacío
    func getGymFavorite(slot: Int) -> Station? {
        guard slot >= 1 && slot <= StationStorage.gymSlotsCount else { return nil }
        return gymFavorites[slot - 1]
    }
    
    /// Elimina una emisora de un slot del modo Gym
    func removeGymFavorite(slot: Int) {
        guard slot >= 1 && slot <= StationStorage.gymSlotsCount else { return }
        gymFavorites[slot - 1] = nil
    }
    
    // MARK: - Favorites Methods
    
    /// Añade una emisora a favoritos generales
    func addToFavorites(_ station: Station) {
        guard !favorites.contains(station) else { return }
        favorites.insert(station, at: 0)
    }
    
    /// Elimina una emisora de favoritos generales
    func removeFromFavorites(_ station: Station) {
        favorites.removeAll { $0.id == station.id }
    }
    
    /// Comprueba si una emisora está en favoritos
    func isFavorite(_ station: Station) -> Bool {
        favorites.contains(station)
    }
    
    /// Alterna el estado de favorito de una emisora
    func toggleFavorite(_ station: Station) {
        if isFavorite(station) {
            removeFromFavorites(station)
        } else {
            addToFavorites(station)
        }
    }
    
    // MARK: - Recent Stations Methods
    
    /// Añade una emisora al historial reciente
    func addToRecent(_ station: Station) {
        // Eliminar si ya existe para moverla al principio
        recentStations.removeAll { $0.id == station.id }
        
        // Insertar al principio
        recentStations.insert(station, at: 0)
        
        // Limitar el tamaño
        if recentStations.count > maxRecentStations {
            recentStations = Array(recentStations.prefix(maxRecentStations))
        }
    }
    
    /// Limpia el historial reciente
    func clearRecentStations() {
        recentStations = []
    }
    
    // MARK: - Navigation Methods
    
    /// Obtiene la siguiente emisora en la lista de navegación
    /// Prioriza recentStations, si está vacío usa gymFavorites
    func nextStation(from current: Station?) -> Station? {
        let list = getNavigationList()
        guard !list.isEmpty else { return nil }
        
        guard let current = current,
              let currentIndex = list.firstIndex(of: current) else {
            return list.first
        }
        
        let nextIndex = (currentIndex + 1) % list.count
        return list[nextIndex]
    }
    
    /// Obtiene la emisora anterior en la lista de navegación
    func previousStation(from current: Station?) -> Station? {
        let list = getNavigationList()
        guard !list.isEmpty else { return nil }
        
        guard let current = current,
              let currentIndex = list.firstIndex(of: current) else {
            return list.last
        }
        
        let previousIndex = currentIndex == 0 ? list.count - 1 : currentIndex - 1
        return list[previousIndex]
    }
    
    /// Obtiene la lista de navegación (recientes o gym favorites)
    private func getNavigationList() -> [Station] {
        if !recentStations.isEmpty {
            return recentStations
        }
        return gymFavorites.compactMap { $0 }
    }
    
    // MARK: - Search in Local
    
    /// Busca una emisora por nombre en favoritos y recientes
    /// - Parameter name: Nombre a buscar
    /// - Returns: La mejor coincidencia local o nil
    func findLocalStation(name: String) -> Station? {
        let searchName = name.lowercased()
        
        // Primero en favoritos
        if let found = favorites.first(where: { 
            $0.name.lowercased().contains(searchName) 
        }) {
            return found
        }
        
        // Luego en gym favorites
        if let found = gymFavorites.compactMap({ $0 }).first(where: { 
            $0.name.lowercased().contains(searchName) 
        }) {
            return found
        }
        
        // Finalmente en recientes
        if let found = recentStations.first(where: { 
            $0.name.lowercased().contains(searchName) 
        }) {
            return found
        }
        
        return nil
    }
    
    // MARK: - Private Save Methods
    
    private func saveGymFavorites() {
        if let data = try? encoder.encode(gymFavorites) {
            defaults.set(data, forKey: Keys.gymFavorites)
        }
    }
    
    private func saveFavorites() {
        if let data = try? encoder.encode(favorites) {
            defaults.set(data, forKey: Keys.favorites)
        }
    }
    
    private func saveRecentStations() {
        if let data = try? encoder.encode(recentStations) {
            defaults.set(data, forKey: Keys.recentStations)
        }
    }
    
    private func saveLastPlayedStation() {
        if let station = lastPlayedStation,
           let data = try? encoder.encode(station) {
            defaults.set(data, forKey: Keys.lastPlayedStation)
        } else {
            defaults.removeObject(forKey: Keys.lastPlayedStation)
        }
    }
}
