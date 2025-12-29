//
//  HomeView.swift
//  GymRadio
//
//  Vista principal rediseñada con estilo moderno
//

import SwiftUI

struct HomeView: View {
    @StateObject private var playbackManager = PlaybackManager.shared
    @StateObject private var storage = StationStorage.shared
    
    @State private var searchText = ""
    @State private var searchResults: [Station] = []
    @State private var isSearching = false
    @State private var searchError: String?
    @State private var showingGymSlotPicker = false
    @State private var stationForGymSlot: Station?
    @State private var selectedTab = 0
    
    // Emisoras cargadas desde RadioBrowser
    @State private var popularStations: [Station] = []
    @State private var isLoadingStations = false
    @State private var selectedCategory = "Top"
    
    private let categories = ["Top", "España", "Dance", "Rock", "Pop", "Hip Hop"]
    
    var body: some View {
        ZStack {
            // Fondo con gradiente
            LinearGradient(
                colors: [Color.black, Color(red: 0.1, green: 0.1, blue: 0.15)],
                startPoint: .top,
                endPoint: .bottom
            )
            .ignoresSafeArea()
            
            ScrollView(showsIndicators: false) {
                VStack(spacing: 24) {
                    // Header con logo
                    headerView
                    
                    // Now Playing Card
                    nowPlayingCard
                    
                    // Controles de reproducción
                    playbackControlsView
                    
                    // Modo GYM
                    gymSection
                    
                    // Emisoras populares o búsqueda
                    stationsSection
                }
                .padding(.horizontal, 20)
                .padding(.bottom, 40)
            }
        }
        .preferredColorScheme(.dark)
        .sheet(isPresented: $showingGymSlotPicker) {
            GymSlotPickerSheet(station: stationForGymSlot) { slot in
                if let station = stationForGymSlot {
                    storage.setGymFavorite(station, slot: slot)
                }
                showingGymSlotPicker = false
                stationForGymSlot = nil
            }
            .presentationDetents([.medium])
            .presentationDragIndicator(.visible)
        }
        .task {
            // Cargar emisoras al iniciar
            await loadStationsForCategory(selectedCategory)
        }
    }
    
    // MARK: - Header
    
    private var headerView: some View {
        HStack {
            VStack(alignment: .leading, spacing: 4) {
                Text("GymRadio")
                    .font(.system(size: 32, weight: .bold))
                    .foregroundStyle(
                        LinearGradient(
                            colors: [.orange, .red],
                            startPoint: .leading,
                            endPoint: .trailing
                        )
                    )
                Text("Tu música para entrenar")
                    .font(.subheadline)
                    .foregroundColor(.gray)
            }
            
            Spacer()
            
            // Indicador de reproducción
            if playbackManager.isPlaying {
                Image(systemName: "waveform")
                    .font(.title2)
                    .foregroundStyle(.green)
                    .symbolEffect(.variableColor.iterative)
            }
        }
        .padding(.top, 20)
    }
    
    // MARK: - Now Playing Card
    
    private var nowPlayingCard: some View {
        VStack(spacing: 16) {
            // Icono/Imagen de la emisora
            ZStack {
                Circle()
                    .fill(
                        LinearGradient(
                            colors: playbackManager.isPlaying ? [.orange, .red] : [.gray.opacity(0.3), .gray.opacity(0.5)],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        )
                    )
                    .frame(width: 120, height: 120)
                
                if playbackManager.isPlaying {
                    // Animación de ondas
                    ForEach(0..<3) { i in
                        Circle()
                            .stroke(Color.orange.opacity(0.3), lineWidth: 2)
                            .frame(width: 120 + CGFloat(i * 30), height: 120 + CGFloat(i * 30))
                            .scaleEffect(playbackManager.isPlaying ? 1.2 : 1)
                            .opacity(playbackManager.isPlaying ? 0 : 0.5)
                            .animation(
                                .easeInOut(duration: 1.5)
                                .repeatForever(autoreverses: false)
                                .delay(Double(i) * 0.3),
                                value: playbackManager.isPlaying
                            )
                    }
                }
                
                Image(systemName: playbackManager.isPlaying ? "radio" : "radio")
                    .font(.system(size: 50))
                    .foregroundColor(.white)
            }
            .frame(height: 140)
            
            // Nombre de la emisora
            Text(playbackManager.currentStation?.name ?? "Selecciona una emisora")
                .font(.title2)
                .fontWeight(.bold)
                .foregroundColor(.white)
                .multilineTextAlignment(.center)
                .lineLimit(2)
            
            // Estado
            HStack(spacing: 8) {
                Circle()
                    .fill(statusColor)
                    .frame(width: 8, height: 8)
                
                Text(playbackManager.status.displayText)
                    .font(.subheadline)
                    .foregroundColor(.gray)
            }
            
            // Info adicional
            if let station = playbackManager.currentStation {
                HStack(spacing: 12) {
                    if !station.country.isEmpty {
                        Label(station.country, systemImage: "globe")
                            .font(.caption)
                            .foregroundColor(.gray)
                    }
                    if !station.tags.isEmpty {
                        let tag = station.tagsArray.first ?? ""
                        if !tag.isEmpty {
                            Label(tag, systemImage: "music.note")
                                .font(.caption)
                                .foregroundColor(.gray)
                        }
                    }
                }
            }
        }
        .padding(24)
        .frame(maxWidth: .infinity)
        .background(
            RoundedRectangle(cornerRadius: 24)
                .fill(Color.white.opacity(0.05))
                .overlay(
                    RoundedRectangle(cornerRadius: 24)
                        .stroke(Color.white.opacity(0.1), lineWidth: 1)
                )
        )
    }
    
    private var statusColor: Color {
        switch playbackManager.status {
        case .playing: return .green
        case .connecting, .buffering, .retrying: return .orange
        case .failed: return .red
        default: return .gray
        }
    }
    
    // MARK: - Playback Controls
    
    private var playbackControlsView: some View {
        HStack(spacing: 40) {
            // Anterior
            Button {
                playbackManager.previousStation()
            } label: {
                Image(systemName: "backward.fill")
                    .font(.title)
                    .foregroundColor(.white)
            }
            
            // Play/Pause
            Button {
                if playbackManager.currentStation != nil {
                    playbackManager.togglePlayPause()
                } else if let first = popularStations.first {
                    playbackManager.play(station: first)
                }
            } label: {
                ZStack {
                    Circle()
                        .fill(
                            LinearGradient(
                                colors: [.orange, .red],
                                startPoint: .topLeading,
                                endPoint: .bottomTrailing
                            )
                        )
                        .frame(width: 72, height: 72)
                    
                    Image(systemName: playbackManager.isPlaying ? "pause.fill" : "play.fill")
                        .font(.system(size: 28))
                        .foregroundColor(.white)
                        .offset(x: playbackManager.isPlaying ? 0 : 2)
                }
            }
            
            // Siguiente
            Button {
                playbackManager.nextStation()
            } label: {
                Image(systemName: "forward.fill")
                    .font(.title)
                    .foregroundColor(.white)
            }
        }
        .padding(.vertical, 8)
    }
    
    // MARK: - GYM Section
    
    private var gymSection: some View {
        VStack(alignment: .leading, spacing: 16) {
            HStack {
                Image(systemName: "dumbbell.fill")
                    .foregroundStyle(.orange)
                Text("Modo GYM")
                    .font(.headline)
                    .foregroundColor(.white)
                
                Spacer()
                
                // Botón para cargar emisoras recomendadas
                if storage.gymFavorites.compactMap({ $0 }).isEmpty {
                    Button("Cargar") {
                        loadGymStationsFromRadioBrowser()
                    }
                    .font(.caption)
                    .foregroundColor(.orange)
                }
            }
            
            LazyVGrid(columns: [
                GridItem(.flexible(), spacing: 12),
                GridItem(.flexible(), spacing: 12),
                GridItem(.flexible(), spacing: 12)
            ], spacing: 12) {
                ForEach(1...6, id: \.self) { slot in
                    GymSlotCard(
                        slot: slot,
                        station: storage.gymFavorites[safe: slot - 1] ?? nil,
                        isPlaying: isCurrentGymSlot(slot)
                    ) {
                        if let station = storage.getGymFavorite(slot: slot) {
                            playbackManager.play(station: station)
                        }
                    }
                }
            }
        }
    }
    
    private func isCurrentGymSlot(_ slot: Int) -> Bool {
        guard let current = playbackManager.currentStation,
              let gymStation = storage.gymFavorites[safe: slot - 1] else {
            return false
        }
        return current.id == gymStation?.id
    }
    
    private func loadGymStationsFromRadioBrowser() {
        Task {
            do {
                let stations = try await RadioBrowserClient.shared.getTopStations(limit: 6)
                await MainActor.run {
                    for (index, station) in stations.prefix(6).enumerated() {
                        storage.setGymFavorite(station, slot: index + 1)
                    }
                }
            } catch {
                print("Error cargando emisoras GYM: \(error)")
            }
        }
    }
    
    // MARK: - Stations Section
    
    private var stationsSection: some View {
        VStack(alignment: .leading, spacing: 16) {
            // Búsqueda
            HStack(spacing: 12) {
                HStack {
                    Image(systemName: "magnifyingglass")
                        .foregroundColor(.gray)
                    
                    TextField("Buscar emisoras...", text: $searchText)
                        .foregroundColor(.white)
                        .autocorrectionDisabled()
                        .onSubmit {
                            performSearch()
                        }
                    
                    if !searchText.isEmpty {
                        Button {
                            searchText = ""
                            searchResults = []
                        } label: {
                            Image(systemName: "xmark.circle.fill")
                                .foregroundColor(.gray)
                        }
                    }
                }
                .padding(12)
                .background(Color.white.opacity(0.1))
                .cornerRadius(12)
                
                if !searchText.isEmpty {
                    Button {
                        performSearch()
                    } label: {
                        Image(systemName: "arrow.right.circle.fill")
                            .font(.title2)
                            .foregroundStyle(.orange)
                    }
                    .disabled(isSearching)
                }
            }
            
            // Categorías
            if searchText.isEmpty && searchResults.isEmpty {
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 12) {
                        ForEach(categories, id: \.self) { category in
                            CategoryPill(
                                title: category,
                                isSelected: selectedCategory == category
                            ) {
                                selectedCategory = category
                                Task {
                                    await loadStationsForCategory(category)
                                }
                            }
                        }
                    }
                }
            }
            
            // Estado de carga
            if isSearching || isLoadingStations {
                HStack {
                    ProgressView()
                        .tint(.orange)
                    Text(isSearching ? "Buscando..." : "Cargando emisoras...")
                        .foregroundColor(.gray)
                }
                .frame(maxWidth: .infinity)
                .padding()
            }
            
            // Error
            if let error = searchError {
                Text(error)
                    .foregroundColor(.red)
                    .font(.caption)
            }
            
            // Resultados de búsqueda
            if !searchResults.isEmpty {
                Text("Resultados")
                    .font(.headline)
                    .foregroundColor(.white)
                
                ForEach(searchResults.prefix(15)) { station in
                    StationRow(
                        station: station,
                        isPlaying: playbackManager.currentStation?.id == station.id
                    ) {
                        playbackManager.play(station: station)
                    } onAddToGym: {
                        stationForGymSlot = station
                        showingGymSlotPicker = true
                    }
                }
            } 
            // Emisoras por categoría
            else if searchText.isEmpty && !popularStations.isEmpty {
                HStack {
                    Text(selectedCategory == "Top" ? "🔥 Top Mundial" : 
                         selectedCategory == "España" ? "🇪🇸 España" :
                         "🎵 \(selectedCategory)")
                        .font(.headline)
                        .foregroundColor(.white)
                    
                    Spacer()
                    
                    Button {
                        Task {
                            await loadStationsForCategory(selectedCategory)
                        }
                    } label: {
                        Image(systemName: "arrow.clockwise")
                            .foregroundColor(.orange)
                    }
                }
                
                ForEach(popularStations) { station in
                    StationRow(
                        station: station,
                        isPlaying: playbackManager.currentStation?.id == station.id
                    ) {
                        playbackManager.play(station: station)
                    } onAddToGym: {
                        stationForGymSlot = station
                        showingGymSlotPicker = true
                    }
                }
            }
            // Estado vacío
            else if !isLoadingStations && popularStations.isEmpty && searchResults.isEmpty {
                VStack(spacing: 16) {
                    Image(systemName: "antenna.radiowaves.left.and.right.slash")
                        .font(.system(size: 50))
                        .foregroundColor(.gray)
                    Text("No hay emisoras")
                        .foregroundColor(.gray)
                    Button("Reintentar") {
                        Task {
                            await loadStationsForCategory(selectedCategory)
                        }
                    }
                    .foregroundColor(.orange)
                }
                .frame(maxWidth: .infinity)
                .padding(.vertical, 40)
            }
        }
    }
    
    // MARK: - Load Stations from RadioBrowser
    
    private func loadStationsForCategory(_ category: String) async {
        isLoadingStations = true
        searchError = nil
        
        do {
            let stations: [Station]
            
            switch category {
            case "Top":
                stations = try await RadioBrowserClient.shared.getTopStations(limit: 20)
            case "España":
                stations = try await RadioBrowserClient.shared.getSpanishStations(limit: 20)
            case "Dance":
                stations = try await RadioBrowserClient.shared.getStationsByTag("dance", limit: 20)
            case "Rock":
                stations = try await RadioBrowserClient.shared.getStationsByTag("rock", limit: 20)
            case "Pop":
                stations = try await RadioBrowserClient.shared.getStationsByTag("pop", limit: 20)
            case "Hip Hop":
                stations = try await RadioBrowserClient.shared.getStationsByTag("hip hop", limit: 20)
            default:
                stations = try await RadioBrowserClient.shared.getTopStations(limit: 20)
            }
            
            await MainActor.run {
                popularStations = stations
                isLoadingStations = false
            }
        } catch {
            await MainActor.run {
                searchError = "Error: \(error.localizedDescription)"
                isLoadingStations = false
            }
        }
    }
    
    // MARK: - Search
    
    private func performSearch() {
        guard !searchText.isEmpty else { return }
        
        isSearching = true
        searchError = nil
        
        Task {
            do {
                let results = try await RadioBrowserClient.shared.searchByText(searchText)
                await MainActor.run {
                    searchResults = results
                    isSearching = false
                    if results.isEmpty {
                        searchError = "No se encontraron emisoras"
                    }
                }
            } catch {
                await MainActor.run {
                    searchError = error.localizedDescription
                    isSearching = false
                }
            }
        }
    }
}

// MARK: - GYM Slot Card

struct GymSlotCard: View {
    let slot: Int
    let station: Station?
    let isPlaying: Bool
    let action: () -> Void
    
    var body: some View {
        Button(action: action) {
            VStack(spacing: 6) {
                ZStack {
                    RoundedRectangle(cornerRadius: 12)
                        .fill(isPlaying ? Color.orange.opacity(0.3) : Color.white.opacity(0.05))
                        .overlay(
                            RoundedRectangle(cornerRadius: 12)
                                .stroke(isPlaying ? Color.orange : Color.white.opacity(0.1), lineWidth: isPlaying ? 2 : 1)
                        )
                    
                    VStack(spacing: 4) {
                        Text("\(slot)")
                            .font(.system(size: 24, weight: .bold))
                            .foregroundColor(isPlaying ? .orange : .white.opacity(0.5))
                        
                        if let station = station {
                            Text(station.name)
                                .font(.system(size: 10, weight: .medium))
                                .foregroundColor(.white)
                                .lineLimit(2)
                                .multilineTextAlignment(.center)
                        } else {
                            Text("Vacío")
                                .font(.system(size: 10))
                                .foregroundColor(.gray)
                        }
                    }
                    .padding(8)
                }
                .frame(height: 80)
            }
        }
        .buttonStyle(.plain)
        .disabled(station == nil)
    }
}

// MARK: - Station Row

struct StationRow: View {
    let station: Station
    let isPlaying: Bool
    let onPlay: () -> Void
    let onAddToGym: () -> Void
    
    var body: some View {
        HStack(spacing: 12) {
            // Icono
            ZStack {
                RoundedRectangle(cornerRadius: 10)
                    .fill(isPlaying ? Color.orange.opacity(0.2) : Color.white.opacity(0.05))
                    .frame(width: 50, height: 50)
                
                if isPlaying {
                    Image(systemName: "waveform")
                        .foregroundStyle(.orange)
                        .symbolEffect(.variableColor.iterative)
                } else {
                    Image(systemName: "radio")
                        .foregroundColor(.gray)
                }
            }
            
            // Info
            VStack(alignment: .leading, spacing: 4) {
                Text(station.name)
                    .font(.subheadline)
                    .fontWeight(.medium)
                    .foregroundColor(.white)
                    .lineLimit(1)
                
                HStack(spacing: 8) {
                    if !station.country.isEmpty {
                        Text(station.country)
                    }
                    if let tag = station.tagsArray.first, !tag.isEmpty {
                        Text("• \(tag)")
                    }
                }
                .font(.caption)
                .foregroundColor(.gray)
                .lineLimit(1)
            }
            
            Spacer()
            
            // Botón Gym
            Button(action: onAddToGym) {
                Image(systemName: "dumbbell")
                    .font(.caption)
                    .foregroundColor(.orange)
                    .padding(8)
                    .background(Color.orange.opacity(0.2))
                    .clipShape(Circle())
            }
            
            // Botón Play
            Button(action: onPlay) {
                Image(systemName: isPlaying ? "pause.fill" : "play.fill")
                    .font(.caption)
                    .foregroundColor(.white)
                    .padding(10)
                    .background(
                        LinearGradient(
                            colors: [.orange, .red],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        )
                    )
                    .clipShape(Circle())
            }
        }
        .padding(12)
        .background(
            RoundedRectangle(cornerRadius: 14)
                .fill(Color.white.opacity(0.05))
        )
    }
}

// MARK: - Gym Slot Picker Sheet

struct GymSlotPickerSheet: View {
    let station: Station?
    let onSelect: (Int) -> Void
    
    @StateObject private var storage = StationStorage.shared
    @Environment(\.dismiss) private var dismiss
    
    var body: some View {
        NavigationStack {
            ZStack {
                Color.black.ignoresSafeArea()
                
                VStack(spacing: 24) {
                    if let station = station {
                        VStack(spacing: 8) {
                            Image(systemName: "dumbbell.fill")
                                .font(.largeTitle)
                                .foregroundStyle(.orange)
                            
                            Text("Añadir a Modo GYM")
                                .font(.title2)
                                .fontWeight(.bold)
                                .foregroundColor(.white)
                            
                            Text(station.name)
                                .font(.subheadline)
                                .foregroundColor(.gray)
                        }
                        .padding(.top)
                    }
                    
                    LazyVGrid(columns: [
                        GridItem(.flexible()),
                        GridItem(.flexible())
                    ], spacing: 16) {
                        ForEach(1...6, id: \.self) { slot in
                            Button {
                                onSelect(slot)
                            } label: {
                                VStack(spacing: 8) {
                                    Text("Slot \(slot)")
                                        .font(.headline)
                                        .foregroundColor(.white)
                                    
                                    if let existing = storage.gymFavorites[safe: slot - 1] ?? nil {
                                        Text(existing.name)
                                            .font(.caption)
                                            .foregroundColor(.gray)
                                            .lineLimit(1)
                                        
                                        Text("Reemplazar")
                                            .font(.caption2)
                                            .foregroundColor(.orange)
                                    } else {
                                        Text("Vacío")
                                            .font(.caption)
                                            .foregroundColor(.gray)
                                    }
                                }
                                .frame(maxWidth: .infinity)
                                .frame(height: 90)
                                .background(
                                    RoundedRectangle(cornerRadius: 16)
                                        .fill(Color.white.opacity(0.05))
                                        .overlay(
                                            RoundedRectangle(cornerRadius: 16)
                                                .stroke(Color.white.opacity(0.1), lineWidth: 1)
                                        )
                                )
                            }
                            .buttonStyle(.plain)
                        }
                    }
                    .padding(.horizontal)
                    
                    Spacer()
                }
            }
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancelar") {
                        dismiss()
                    }
                    .foregroundColor(.orange)
                }
            }
        }
        .preferredColorScheme(.dark)
    }
}

// MARK: - Array Extension

extension Array {
    subscript(safe index: Int) -> Element? {
        guard index >= 0 && index < count else { return nil }
        return self[index]
    }
}

// MARK: - Category Pill

struct CategoryPill: View {
    let title: String
    let isSelected: Bool
    let action: () -> Void
    
    var body: some View {
        Button(action: action) {
            Text(title)
                .font(.subheadline)
                .fontWeight(isSelected ? .semibold : .regular)
                .foregroundColor(isSelected ? .black : .white)
                .padding(.horizontal, 16)
                .padding(.vertical, 8)
                .background(
                    Capsule()
                        .fill(isSelected ? Color.orange : Color.white.opacity(0.1))
                )
        }
        .buttonStyle(.plain)
    }
}

// MARK: - Preview

#Preview {
    HomeView()
}
