//
//  GymRadioApp.swift
//  GymRadio
//
//  Punto de entrada de la aplicación GymRadio.
//  App personal de radio para iPhone con soporte para:
//  - Reproducción en background
//  - Controles de lock screen y AirPods
//  - Integración con Siri (iOS 17+)
//
//  ━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━
//  CONFIGURACIÓN REQUERIDA EN XCODE:
//  ━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━
//
//  1. BACKGROUND MODES (obligatorio para audio en background):
//     - Target > Signing & Capabilities > + Capability
//     - Buscar "Background Modes"
//     - Marcar: "Audio, AirPlay, and Picture in Picture"
//
//  2. APP INTENTS (automático en iOS 17+):
//     - Los App Intents se registran automáticamente
//     - Si hay problemas, revisar que AppShortcutsProvider está en el target
//
//  3. NO SE NECESITAN PERMISOS ADICIONALES:
//     - No hace falta NSMicrophoneUsageDescription (no grabamos)
//     - No hace falta permisos de red especiales (URLSession funciona)
//
//  ━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━

import SwiftUI

@main
struct GymRadioApp: App {
    
    // Inicializar el PlaybackManager al arrancar la app
    // Esto asegura que la sesión de audio y los comandos remotos
    // estén configurados desde el principio
    @StateObject private var playbackManager = PlaybackManager.shared
    @StateObject private var storage = StationStorage.shared
    
    var body: some Scene {
        WindowGroup {
            HomeView()
                .environmentObject(playbackManager)
                .environmentObject(storage)
                .onAppear {
                    // El PlaybackManager ya se inicializa como singleton
                    // pero nos aseguramos de que la referencia exista
                    _ = playbackManager.currentStation
                }
        }
    }
}
