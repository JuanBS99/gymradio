//
//  PlaybackManager.swift
//  GymRadio
//
//  Gestor de reproducción de audio OPTIMIZADO para iPhone 17 Air:
//  - Reproducción en background (pantalla bloqueada)
//  - Controles de lock screen y Now Playing
//  - Controles remotos (AirPods, auriculares)
//  - Manejo de interrupciones y reconexión automática
//  - Gestión eficiente de recursos y batería
//  - Buffering adaptativo según modo de energía
//
//  IMPORTANTE: Requiere activar en Xcode:
//  Target > Signing & Capabilities > + Capability > Background Modes > Audio, AirPlay, and Picture in Picture
//

import Foundation
import AVFoundation
import MediaPlayer
import Combine
import os.log

// Logger para debugging eficiente
private let logger = Logger(subsystem: "com.gymradio.app", category: "Playback")

/// Estado de reproducción
enum PlaybackStatus: Equatable {
    case idle
    case connecting
    case playing
    case paused
    case buffering
    case retrying(attempt: Int)
    case failed(String)
    
    var displayText: String {
        switch self {
        case .idle:
            return "Listo"
        case .connecting:
            return "Conectando..."
        case .playing:
            return "En directo"
        case .paused:
            return "Pausado"
        case .buffering:
            return "Cargando..."
        case .retrying(let attempt):
            return "Reintentando (\(attempt))..."
        case .failed(let error):
            return "Error: \(error)"
        }
    }
    
    var isActive: Bool {
        switch self {
        case .playing, .connecting, .retrying, .buffering:
            return true
        default:
            return false
        }
    }
}

/// Gestor principal de reproducción - Singleton optimizado para iPhone 17 Air
@MainActor
final class PlaybackManager: ObservableObject {
    
    // MARK: - Published Properties
    
    /// Emisora actualmente seleccionada/reproduciéndose
    @Published private(set) var currentStation: Station?
    
    /// Estado de reproducción
    @Published private(set) var status: PlaybackStatus = .idle
    
    /// Si está reproduciendo activamente
    @Published private(set) var isPlaying: Bool = false
    
    // MARK: - Private Properties
    
    private var player: AVPlayer?
    private var playerItem: AVPlayerItem?
    private var playerObserver: NSKeyValueObservation?
    private var timeControlObserver: NSKeyValueObservation?
    private var bufferObserver: NSKeyValueObservation?
    
    private let storage = StationStorage.shared
    
    /// Delays para reintentos (backoff exponencial optimizado)
    private let retryDelays: [TimeInterval] = [0.5, 1, 2, 5, 10]
    private var currentRetryAttempt = 0
    private var retryTask: Task<Void, Never>?
    
    /// Para manejar interrupciones
    private var wasPlayingBeforeInterruption = false
    
    /// Optimización: Timer para liberar recursos cuando no se usa
    private var idleTimer: Timer?
    private let idleTimeout: TimeInterval = 300 // 5 minutos
    
    /// Optimización: Detectar modo de bajo consumo
    private var isLowPowerMode: Bool {
        ProcessInfo.processInfo.isLowPowerModeEnabled
    }
    
    // MARK: - Singleton
    
    static let shared = PlaybackManager()
    
    // MARK: - Initialization
    
    private init() {
        setupAudioSession()
        setupRemoteCommands()
        setupNotifications()
        
        // Cargar última emisora
        if let lastStation = storage.lastPlayedStation {
            currentStation = lastStation
        }
        
        logger.info("✅ PlaybackManager inicializado - Optimizado para iPhone 17 Air")
    }
    
    // MARK: - Public Playback Methods
    
    /// Reproduce una emisora
    /// - Parameter station: Emisora a reproducir
    func play(station: Station) {
        // Cancelar reintentos pendientes
        retryTask?.cancel()
        retryTask = nil
        currentRetryAttempt = 0
        
        // Cancelar idle timer
        idleTimer?.invalidate()
        idleTimer = nil
        
        // Detener reproducción actual
        stopPlayback()
        
        // Validar URL
        guard let url = station.streamURL else {
            status = .failed("URL inválida")
            return
        }
        
        // Actualizar estado
        currentStation = station
        status = .connecting
        
        // Guardar en historial y última emisora
        storage.addToRecent(station)
        storage.lastPlayedStation = station
        
        // Crear player optimizado
        createOptimizedPlayer(with: url)
        
        // Actualizar Now Playing
        updateNowPlaying()
        
        logger.info("▶️ Reproduciendo: \(station.name)")
    }
    
    /// Alterna entre play y pause
    func togglePlayPause() {
        if isPlaying {
            pause()
        } else if let station = currentStation {
            // Si hay emisora pero no está reproduciendo, reanudar
            if player != nil {
                resume()
            } else {
                play(station: station)
            }
        }
    }
    
    /// Pausa la reproducción
    func pause() {
        player?.pause()
        isPlaying = false
        status = .paused
        updateNowPlaying()
        
        // Iniciar timer para liberar recursos si está mucho tiempo pausado
        startIdleTimer()
        
        logger.info("⏸ Pausado")
    }
    
    /// Reanuda la reproducción
    func resume() {
        // Cancelar idle timer
        idleTimer?.invalidate()
        idleTimer = nil
        
        player?.play()
        isPlaying = true
        status = .playing
        updateNowPlaying()
        
        logger.info("▶️ Reanudado")
    }
    
    /// Detiene completamente la reproducción
    func stop() {
        retryTask?.cancel()
        retryTask = nil
        idleTimer?.invalidate()
        idleTimer = nil
        stopPlayback()
        status = .idle
        isPlaying = false
        updateNowPlaying()
        
        logger.info("⏹ Detenido")
    }
    
    /// Cambia a la siguiente emisora
    func nextStation() {
        guard let next = storage.nextStation(from: currentStation) else { return }
        play(station: next)
    }
    
    /// Cambia a la emisora anterior
    func previousStation() {
        guard let previous = storage.previousStation(from: currentStation) else { return }
        play(station: previous)
    }
    
    /// Reproduce un favorito del modo Gym (1-6)
    /// - Parameter slot: Número de slot (1-6)
    func playGymFavorite(slot: Int) {
        guard let station = storage.getGymFavorite(slot: slot) else {
            status = .failed("Favorito \(slot) vacío")
            return
        }
        play(station: station)
    }
    
    /// Reproduce una emisora por nombre (para Siri)
    /// Busca primero en local, luego en RadioBrowser
    /// - Parameter name: Nombre de la emisora
    func playStation(byName name: String) async {
        // Primero buscar en local (favoritos, recientes)
        if let localStation = storage.findLocalStation(name: name) {
            play(station: localStation)
            return
        }
        
        // Si no, buscar en RadioBrowser
        status = .connecting
        
        do {
            if let station = try await RadioBrowserClient.shared.findBestMatch(for: name) {
                play(station: station)
            } else {
                status = .failed("No encontrada: \(name)")
            }
        } catch {
            status = .failed(error.localizedDescription)
        }
    }
    
    // MARK: - Audio Session Setup (Optimizado para iPhone 17 Air)
    
    /// Configura la sesión de audio optimizada para eficiencia energética
    /// IMPORTANTE: También hay que activar Background Modes > Audio en Xcode
    private func setupAudioSession() {
        do {
            let session = AVAudioSession.sharedInstance()
            
            // Categoría playback para seguir sonando con pantalla bloqueada
            // Opciones para AirPlay y Bluetooth (AirPods, auriculares BT)
            try session.setCategory(
                .playback,
                mode: .default,
                options: [.allowAirPlay, .allowBluetoothA2DP]
            )
            
            // Configurar buffer más grande para reducir CPU y batería
            try session.setPreferredIOBufferDuration(0.1) // 100ms buffer
            
            // Activar la sesión
            try session.setActive(true, options: .notifyOthersOnDeactivation)
            
            logger.info("✅ Audio session configurada - Optimizada para eficiencia energética")
            
        } catch {
            logger.error("❌ Error configurando audio session: \(error.localizedDescription)")
        }
    }
    
    // MARK: - Remote Commands Setup
    
    /// Configura los controles remotos (lock screen, AirPods, etc.)
    private func setupRemoteCommands() {
        let commandCenter = MPRemoteCommandCenter.shared()
        
        // Play
        commandCenter.playCommand.isEnabled = true
        commandCenter.playCommand.addTarget { [weak self] _ in
            Task { @MainActor in
                self?.togglePlayPause()
            }
            return .success
        }
        
        // Pause
        commandCenter.pauseCommand.isEnabled = true
        commandCenter.pauseCommand.addTarget { [weak self] _ in
            Task { @MainActor in
                self?.pause()
            }
            return .success
        }
        
        // Toggle Play/Pause
        commandCenter.togglePlayPauseCommand.isEnabled = true
        commandCenter.togglePlayPauseCommand.addTarget { [weak self] _ in
            Task { @MainActor in
                self?.togglePlayPause()
            }
            return .success
        }
        
        // Next Track -> Siguiente emisora
        commandCenter.nextTrackCommand.isEnabled = true
        commandCenter.nextTrackCommand.addTarget { [weak self] _ in
            Task { @MainActor in
                self?.nextStation()
            }
            return .success
        }
        
        // Previous Track -> Emisora anterior
        commandCenter.previousTrackCommand.isEnabled = true
        commandCenter.previousTrackCommand.addTarget { [weak self] _ in
            Task { @MainActor in
                self?.previousStation()
            }
            return .success
        }
        
        // Stop
        commandCenter.stopCommand.isEnabled = true
        commandCenter.stopCommand.addTarget { [weak self] _ in
            Task { @MainActor in
                self?.stop()
            }
            return .success
        }
        
        print("✅ Remote commands configurados")
    }
    
    // MARK: - Now Playing Info
    
    /// Actualiza la información mostrada en lock screen y control center
    func updateNowPlaying() {
        var nowPlayingInfo = [String: Any]()
        
        // Título (nombre de la emisora)
        nowPlayingInfo[MPMediaItemPropertyTitle] = currentStation?.name ?? "GymRadio"
        
        // Artista (país o "Radio en directo")
        if let country = currentStation?.country, !country.isEmpty {
            nowPlayingInfo[MPMediaItemPropertyArtist] = country
        } else {
            nowPlayingInfo[MPMediaItemPropertyArtist] = "Radio en directo"
        }
        
        // Álbum (tags/género)
        if let tags = currentStation?.tags, !tags.isEmpty {
            let firstTag = tags.split(separator: ",").first.map(String.init) ?? tags
            nowPlayingInfo[MPMediaItemPropertyAlbumTitle] = firstTag
        }
        
        // Estado de reproducción
        nowPlayingInfo[MPNowPlayingInfoPropertyPlaybackRate] = isPlaying ? 1.0 : 0.0
        nowPlayingInfo[MPNowPlayingInfoPropertyIsLiveStream] = true
        
        // Aplicar
        MPNowPlayingInfoCenter.default().nowPlayingInfo = nowPlayingInfo
    }
    
    // MARK: - Notifications Setup (iPhone 17 Air - con notificaciones de energía)
    
    /// Configura observadores para interrupciones y cambios de ruta de audio
    private func setupNotifications() {
        let nc = NotificationCenter.default
        
        // Interrupciones (llamadas, alarmas, etc.)
        nc.addObserver(
            self,
            selector: #selector(handleInterruption),
            name: AVAudioSession.interruptionNotification,
            object: AVAudioSession.sharedInstance()
        )
        
        // Cambios de ruta (auriculares conectados/desconectados)
        nc.addObserver(
            self,
            selector: #selector(handleRouteChange),
            name: AVAudioSession.routeChangeNotification,
            object: AVAudioSession.sharedInstance()
        )
        
        // Modo de bajo consumo (importante para iPhone 17 Air con batería compacta)
        nc.addObserver(
            self,
            selector: #selector(handleLowPowerModeChange),
            name: .NSProcessInfoPowerStateDidChange,
            object: nil
        )
        
        // App entrando en background
        nc.addObserver(
            self,
            selector: #selector(handleEnterBackground),
            name: UIApplication.didEnterBackgroundNotification,
            object: nil
        )
    }
    
    /// Maneja interrupciones de audio (llamadas, etc.)
    @objc private func handleInterruption(_ notification: Notification) {
        guard let userInfo = notification.userInfo,
              let typeValue = userInfo[AVAudioSessionInterruptionTypeKey] as? UInt,
              let type = AVAudioSession.InterruptionType(rawValue: typeValue) else {
            return
        }
        
        Task { @MainActor in
            switch type {
            case .began:
                // Interrupción comenzó - guardar estado y pausar
                wasPlayingBeforeInterruption = isPlaying
                if isPlaying {
                    pause()
                }
                logger.info("🔇 Interrupción de audio comenzó")
                
            case .ended:
                // Interrupción terminó - reanudar si estaba reproduciendo
                if let optionsValue = userInfo[AVAudioSessionInterruptionOptionKey] as? UInt {
                    let options = AVAudioSession.InterruptionOptions(rawValue: optionsValue)
                    if options.contains(.shouldResume) && wasPlayingBeforeInterruption {
                        resume()
                        logger.info("🔊 Reanudando después de interrupción")
                    }
                }
                
            @unknown default:
                break
            }
        }
    }
    
    /// Maneja cambios de ruta de audio (auriculares)
    @objc private func handleRouteChange(_ notification: Notification) {
        guard let userInfo = notification.userInfo,
              let reasonValue = userInfo[AVAudioSessionRouteChangeReasonKey] as? UInt,
              let reason = AVAudioSession.RouteChangeReason(rawValue: reasonValue) else {
            return
        }
        
        Task { @MainActor in
            switch reason {
            case .oldDeviceUnavailable:
                // Auriculares desconectados - pausar
                if isPlaying {
                    pause()
                    logger.info("🎧 Auriculares desconectados - pausando")
                }
                
            case .newDeviceAvailable:
                // Nuevos auriculares conectados
                logger.info("🎧 Nuevos auriculares conectados")
                
            default:
                break
            }
        }
    }
    
    /// Maneja cambios en modo de bajo consumo (iPhone 17 Air)
    @objc private func handleLowPowerModeChange(_ notification: Notification) {
        Task { @MainActor in
            if isLowPowerMode {
                logger.info("🔋 Modo bajo consumo activado - Optimizando reproducción")
            } else {
                logger.info("🔋 Modo bajo consumo desactivado")
            }
        }
    }
    
    /// Maneja entrada a background
    @objc private func handleEnterBackground(_ notification: Notification) {
        logger.info("📱 App en background - Audio continúa")
    }
    
    // MARK: - Private Player Methods (Optimizado para iPhone 17 Air)
    
    /// Crea y configura el player con optimizaciones para eficiencia energética
    private func createOptimizedPlayer(with url: URL) {
        // Crear asset con opciones de carga eficiente
        let asset = AVURLAsset(url: url, options: [
            AVURLAssetPreferPreciseDurationAndTimingKey: false // No necesitamos precisión para streaming
        ])
        
        // Crear player item
        playerItem = AVPlayerItem(asset: asset)
        
        // Configurar buffer para eficiencia (más buffer = menos CPU)
        playerItem?.preferredForwardBufferDuration = isLowPowerMode ? 60 : 30 // segundos
        
        // Crear player
        player = AVPlayer(playerItem: playerItem)
        
        // Optimizaciones de reproducción
        player?.automaticallyWaitsToMinimizeStalling = true
        player?.allowsExternalPlayback = true
        
        // Observar estado del player item
        playerObserver = playerItem?.observe(\.status, options: [.new]) { [weak self] item, _ in
            Task { @MainActor in
                self?.handlePlayerItemStatus(item.status)
            }
        }
        
        // Observar time control status para saber si está reproduciendo
        timeControlObserver = player?.observe(\.timeControlStatus, options: [.new]) { [weak self] player, _ in
            Task { @MainActor in
                self?.handleTimeControlStatus(player.timeControlStatus)
            }
        }
        
        // Observar buffer para mostrar estado de carga
        bufferObserver = playerItem?.observe(\.isPlaybackLikelyToKeepUp, options: [.new]) { [weak self] item, _ in
            Task { @MainActor in
                self?.handleBufferStatus(item.isPlaybackLikelyToKeepUp)
            }
        }
        
        // Observar errores
        NotificationCenter.default.addObserver(
            self,
            selector: #selector(playerItemDidFail),
            name: .AVPlayerItemFailedToPlayToEndTime,
            object: playerItem
        )
        
        // Iniciar reproducción
        player?.play()
    }
    
    /// Maneja el estado del buffer
    private func handleBufferStatus(_ isLikelyToKeepUp: Bool) {
        if !isLikelyToKeepUp && status == .playing {
            status = .buffering
        } else if isLikelyToKeepUp && status == .buffering {
            status = .playing
        }
    }
    
    /// Maneja cambios en el estado del player item
    private func handlePlayerItemStatus(_ status: AVPlayerItem.Status) {
        switch status {
        case .readyToPlay:
            self.status = .playing
            isPlaying = true
            currentRetryAttempt = 0
            updateNowPlaying()
            logger.info("✅ Stream listo para reproducir")
            
        case .failed:
            let errorMsg = playerItem?.error?.localizedDescription ?? "Error desconocido"
            logger.error("❌ Error en stream: \(errorMsg)")
            attemptRetry()
            
        case .unknown:
            break
            
        @unknown default:
            break
        }
    }
    
    /// Maneja cambios en el estado de control de tiempo
    private func handleTimeControlStatus(_ status: AVPlayer.TimeControlStatus) {
        switch status {
        case .playing:
            if self.status != .playing {
                self.status = .playing
                isPlaying = true
                updateNowPlaying()
            }
            
        case .paused:
            // Solo actualizar si no estamos reintentando
            if case .retrying = self.status { return }
            isPlaying = false
            
        case .waitingToPlayAtSpecifiedRate:
            // Buffering
            if self.status == .playing {
                self.status = .buffering
            }
            
        @unknown default:
            break
        }
    }
    
    /// Notificación de error en player item
    @objc private func playerItemDidFail(_ notification: Notification) {
        Task { @MainActor in
            logger.error("❌ Player item falló")
            attemptRetry()
        }
    }
    
    /// Intenta reconectar con backoff exponencial
    private func attemptRetry() {
        guard currentRetryAttempt < retryDelays.count else {
            // Máximo de reintentos alcanzado
            status = .failed("No se pudo conectar")
            isPlaying = false
            return
        }
        
        let delay = retryDelays[currentRetryAttempt]
        currentRetryAttempt += 1
        let attempt = currentRetryAttempt
        status = .retrying(attempt: attempt)
        
        logger.info("🔄 Reintentando en \(delay)s (intento \(attempt))")
        
        retryTask = Task { [weak self] in
            try? await Task.sleep(nanoseconds: UInt64(delay * 1_000_000_000))
            
            guard !Task.isCancelled else { return }
            
            // Reintentar con la misma emisora
            await MainActor.run {
                if let station = self?.currentStation, let url = station.streamURL {
                    self?.stopPlayback()
                    self?.status = .connecting
                    self?.createOptimizedPlayer(with: url)
                }
            }
        }
    }
    
    /// Inicia timer para liberar recursos después de inactividad
    private func startIdleTimer() {
        idleTimer?.invalidate()
        idleTimer = Timer.scheduledTimer(withTimeInterval: idleTimeout, repeats: false) { [weak self] _ in
            Task { @MainActor in
                self?.releaseIdleResources()
            }
        }
    }
    
    /// Libera recursos cuando está inactivo mucho tiempo
    private func releaseIdleResources() {
        if status == .paused {
            logger.info("💤 Liberando recursos por inactividad")
            stopPlayback()
            // Mantener el estado y la emisora actual para reanudar rápido
        }
    }
    
    /// Detiene la reproducción y limpia recursos
    private func stopPlayback() {
        playerObserver?.invalidate()
        playerObserver = nil
        
        timeControlObserver?.invalidate()
        timeControlObserver = nil
        
        bufferObserver?.invalidate()
        bufferObserver = nil
        
        if let item = playerItem {
            NotificationCenter.default.removeObserver(
                self,
                name: .AVPlayerItemFailedToPlayToEndTime,
                object: item
            )
        }
        
        player?.pause()
        player = nil
        playerItem = nil
    }
    
    deinit {
        NotificationCenter.default.removeObserver(self)
        idleTimer?.invalidate()
    }
}
