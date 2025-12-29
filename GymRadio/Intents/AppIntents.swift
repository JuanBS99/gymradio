//
//  AppIntents.swift
//  GymRadio
//
//  App Intents para integración con Siri y Shortcuts (iOS 17+)
//
//  FRASES DE EJEMPLO PARA PROBAR CON SIRI:
//  - "Oye Siri, pon Los 40 en GymRadio"
//  - "Oye Siri, siguiente emisora en GymRadio"
//  - "Oye Siri, emisora anterior en GymRadio"
//  - "Oye Siri, pon favorito 1 en GymRadio"
//  - "Oye Siri, pon favorito 3 en GymRadio"
//
//  Las intents se registran automáticamente con AppShortcutsProvider.
//

import AppIntents
import Foundation

// MARK: - Play Station Intent

/// Intent para reproducir una emisora por nombre
/// Siri: "Pon {emisora} en GymRadio"
struct PlayStationIntent: AppIntent {
    static var title: LocalizedStringResource = "Reproducir emisora"
    static var description = IntentDescription("Reproduce una emisora de radio por nombre")
    
    /// Nombre de la emisora a reproducir
    @Parameter(title: "Nombre de la emisora")
    var stationName: String
    
    static var parameterSummary: some ParameterSummary {
        Summary("Pon \(\.$stationName)")
    }
    
    @MainActor
    func perform() async throws -> some IntentResult & ProvidesDialog {
        let playbackManager = PlaybackManager.shared
        
        await playbackManager.playStation(byName: stationName)
        
        // Esperar un poco para ver si se conectó
        try? await Task.sleep(nanoseconds: 500_000_000) // 0.5s
        
        if let station = playbackManager.currentStation {
            return .result(dialog: IntentDialog("Reproduciendo \(station.name)"))
        } else {
            return .result(dialog: IntentDialog("No encontré la emisora \(stationName)"))
        }
    }
    
    static var openAppWhenRun: Bool = false
}

// MARK: - Next Station Intent

/// Intent para cambiar a la siguiente emisora
/// Siri: "Siguiente emisora en GymRadio"
struct NextStationIntent: AppIntent {
    static var title: LocalizedStringResource = "Siguiente emisora"
    static var description = IntentDescription("Cambia a la siguiente emisora de radio")
    
    static var parameterSummary: some ParameterSummary {
        Summary("Siguiente emisora")
    }
    
    @MainActor
    func perform() async throws -> some IntentResult & ProvidesDialog {
        let playbackManager = PlaybackManager.shared
        
        playbackManager.nextStation()
        
        // Esperar a que cambie
        try? await Task.sleep(nanoseconds: 300_000_000) // 0.3s
        
        if let station = playbackManager.currentStation {
            return .result(dialog: IntentDialog("Ahora: \(station.name)"))
        } else {
            return .result(dialog: IntentDialog("No hay más emisoras"))
        }
    }
    
    static var openAppWhenRun: Bool = false
}

// MARK: - Previous Station Intent

/// Intent para cambiar a la emisora anterior
/// Siri: "Emisora anterior en GymRadio"
struct PreviousStationIntent: AppIntent {
    static var title: LocalizedStringResource = "Emisora anterior"
    static var description = IntentDescription("Cambia a la emisora anterior de radio")
    
    static var parameterSummary: some ParameterSummary {
        Summary("Emisora anterior")
    }
    
    @MainActor
    func perform() async throws -> some IntentResult & ProvidesDialog {
        let playbackManager = PlaybackManager.shared
        
        playbackManager.previousStation()
        
        // Esperar a que cambie
        try? await Task.sleep(nanoseconds: 300_000_000) // 0.3s
        
        if let station = playbackManager.currentStation {
            return .result(dialog: IntentDialog("Ahora: \(station.name)"))
        } else {
            return .result(dialog: IntentDialog("No hay emisora anterior"))
        }
    }
    
    static var openAppWhenRun: Bool = false
}

// MARK: - Play Gym Favorite Intent

/// Intent para reproducir un favorito del modo Gym (1-6)
/// Siri: "Pon favorito 1 en GymRadio"
struct PlayGymFavoriteIntent: AppIntent {
    static var title: LocalizedStringResource = "Reproducir favorito Gym"
    static var description = IntentDescription("Reproduce un favorito del modo Gym (1-6)")
    
    /// Número del slot de favorito (1-6)
    @Parameter(
        title: "Número de favorito",
        description: "Número del slot de favorito del 1 al 6",
        inclusiveRange: (1, 6)
    )
    var slotNumber: Int
    
    static var parameterSummary: some ParameterSummary {
        Summary("Pon favorito \(\.$slotNumber)")
    }
    
    @MainActor
    func perform() async throws -> some IntentResult & ProvidesDialog {
        let playbackManager = PlaybackManager.shared
        let storage = StationStorage.shared
        
        // Validar rango
        guard slotNumber >= 1 && slotNumber <= 6 else {
            return .result(dialog: IntentDialog("El número debe estar entre 1 y 6"))
        }
        
        // Verificar si hay emisora en ese slot
        guard let station = storage.getGymFavorite(slot: slotNumber) else {
            return .result(dialog: IntentDialog("El favorito \(slotNumber) está vacío"))
        }
        
        playbackManager.playGymFavorite(slot: slotNumber)
        
        return .result(dialog: IntentDialog("Reproduciendo \(station.name)"))
    }
    
    static var openAppWhenRun: Bool = false
}

// MARK: - Toggle Playback Intent

/// Intent para pausar o reanudar la reproducción
/// Siri: "Pausa GymRadio" / "Reanuda GymRadio"
struct TogglePlaybackIntent: AppIntent {
    static var title: LocalizedStringResource = "Pausar o reanudar"
    static var description = IntentDescription("Pausa o reanuda la reproducción de radio")
    
    static var parameterSummary: some ParameterSummary {
        Summary("Pausar o reanudar radio")
    }
    
    @MainActor
    func perform() async throws -> some IntentResult & ProvidesDialog {
        let playbackManager = PlaybackManager.shared
        
        playbackManager.togglePlayPause()
        
        let status = playbackManager.isPlaying ? "Reproduciendo" : "Pausado"
        return .result(dialog: IntentDialog(stringLiteral: status))
    }
    
    static var openAppWhenRun: Bool = false
}

// MARK: - Stop Radio Intent

/// Intent para detener la reproducción
/// Siri: "Para GymRadio"
struct StopRadioIntent: AppIntent {
    static var title: LocalizedStringResource = "Detener radio"
    static var description = IntentDescription("Detiene la reproducción de radio")
    
    static var parameterSummary: some ParameterSummary {
        Summary("Detener radio")
    }
    
    @MainActor
    func perform() async throws -> some IntentResult & ProvidesDialog {
        let playbackManager = PlaybackManager.shared
        
        playbackManager.stop()
        
        return .result(dialog: IntentDialog("Radio detenida"))
    }
    
    static var openAppWhenRun: Bool = false
}

// MARK: - App Shortcuts Provider

/// Proveedor de atajos para la app
/// Estos atajos aparecen automáticamente en Siri y Shortcuts
struct GymRadioShortcuts: AppShortcutsProvider {
    
    /// Atajos disponibles
    static var appShortcuts: [AppShortcut] {
        
        // Siguiente emisora
        AppShortcut(
            intent: NextStationIntent(),
            phrases: [
                "Siguiente emisora en \(.applicationName)",
                "Siguiente radio en \(.applicationName)",
                "Cambia de emisora en \(.applicationName)",
                "Otra emisora en \(.applicationName)"
            ],
            shortTitle: "Siguiente",
            systemImageName: "forward.fill"
        )
        
        // Emisora anterior
        AppShortcut(
            intent: PreviousStationIntent(),
            phrases: [
                "Emisora anterior en \(.applicationName)",
                "Radio anterior en \(.applicationName)",
                "Vuelve a la emisora anterior en \(.applicationName)"
            ],
            shortTitle: "Anterior",
            systemImageName: "backward.fill"
        )
        
        // Pausar/Reanudar
        AppShortcut(
            intent: TogglePlaybackIntent(),
            phrases: [
                "Pausa \(.applicationName)",
                "Reanuda \(.applicationName)",
                "Pausa la radio en \(.applicationName)",
                "Continúa \(.applicationName)"
            ],
            shortTitle: "Pausar/Reanudar",
            systemImageName: "playpause"
        )
        
        // Detener
        AppShortcut(
            intent: StopRadioIntent(),
            phrases: [
                "Para \(.applicationName)",
                "Detén \(.applicationName)",
                "Para la radio en \(.applicationName)"
            ],
            shortTitle: "Detener",
            systemImageName: "stop.fill"
        )
    }
}
