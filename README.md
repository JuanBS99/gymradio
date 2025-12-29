# 📻 GymRadio - Guía de Prueba

App personal de radio para iPhone con soporte para reproducción en background, controles de lock screen/AirPods, e integración con Siri.

## ⚡ Optimizado para iPhone 17 Air

Esta app está **super optimizada** para el iPhone 17 Air:

- **📱 UI Adaptativa**: Layout dinámico que se ajusta a pantallas estrechas
- **🔋 Eficiencia Energética**: Buffering inteligente según modo de bajo consumo
- **⚙️ Gestión de Recursos**: Liberación automática de recursos tras 5 min de inactividad
- **📶 Buffering Adaptativo**: 60s en modo bajo consumo, 30s normal
- **🎯 iOS 18+**: Target de despliegue optimizado para iOS 18
- **💤 Modo Idle**: Los recursos se liberan si la app está pausada mucho tiempo

---

## 🛠 Configuración Inicial en Xcode

**IMPORTANTE**: Antes de compilar, debes configurar la capability de Background Audio:

1. Abre `GymRadio.xcodeproj` en Xcode 15+
2. Selecciona el target **GymRadio**
3. Ve a la pestaña **Signing & Capabilities**
4. Click en **+ Capability**
5. Busca y añade **Background Modes**
6. Marca la casilla ✅ **Audio, AirPlay, and Picture in Picture**
7. Selecciona tu Team de desarrollo en Signing
8. Compila y ejecuta en un dispositivo físico (el simulador no soporta bien audio en background)

---

## 📋 Guía de Prueba Paso a Paso (8 pasos)

### 1️⃣ Probar Búsqueda y Reproducción Básica
- [ ] Abre la app GymRadio
- [ ] En el campo de búsqueda, escribe "Los 40" o "Rock FM"
- [ ] Pulsa el botón de buscar o Enter
- [ ] Verifica que aparecen resultados de RadioBrowser
- [ ] Pulsa ▶️ en una emisora
- [ ] Verifica que el estado cambia a "Conectando..." y luego "En directo"
- [ ] Verifica que suena el audio

### 2️⃣ Probar Background Audio (Pantalla Bloqueada)
- [ ] Con una emisora reproduciéndose, bloquea la pantalla del iPhone (botón lateral)
- [ ] **VERIFICAR**: El audio debe seguir sonando
- [ ] Espera 30 segundos con la pantalla bloqueada
- [ ] **VERIFICAR**: El audio continúa sin interrupciones
- [ ] Desbloquea y verifica que la UI muestra "En directo"

### 3️⃣ Probar Controles de Lock Screen
- [ ] Con audio reproduciéndose, bloquea la pantalla
- [ ] Enciende la pantalla sin desbloquear (toca o levanta el teléfono)
- [ ] **VERIFICAR**: Aparece el widget de Now Playing con:
  - Nombre de la emisora
  - Botones de control (⏮ ⏸ ⏭)
- [ ] Pulsa ⏸ Pause → El audio debe pausar
- [ ] Pulsa ▶️ Play → El audio debe reanudar
- [ ] Pulsa ⏭ Siguiente → Debe cambiar a otra emisora (si hay recientes/favoritos)

### 4️⃣ Probar Controles de AirPods/Auriculares
- [ ] Conecta unos AirPods o auriculares Bluetooth
- [ ] Reproduce una emisora
- [ ] Bloquea la pantalla
- [ ] **Toca 1 vez** el AirPod/auricular → Play/Pause
- [ ] **Toca 2 veces** → Siguiente emisora
- [ ] **Toca 3 veces** → Emisora anterior
- [ ] **VERIFICAR**: Los controles funcionan con pantalla bloqueada

### 5️⃣ Probar Modo GYM (Favoritos Rápidos)
- [ ] Busca y reproduce una emisora que te guste
- [ ] Pulsa el botón **"Gym"** (icono de mancuerna) junto al nombre
- [ ] Selecciona un slot (1-6) en el picker
- [ ] Repite para asignar 2-3 emisoras más a diferentes slots
- [ ] Pulsa los botones grandes del Modo GYM para cambiar rápidamente entre emisoras
- [ ] **VERIFICAR**: El borde naranja indica la emisora actual

### 6️⃣ Probar Siri (iOS 17+)
Primero, ejecuta la app al menos una vez para registrar los Shortcuts.

**Comandos de voz a probar:**

```
"Oye Siri, pon Los 40 en GymRadio"
```
→ Debe buscar y reproducir la emisora

```
"Oye Siri, siguiente emisora en GymRadio"
```
→ Debe cambiar a la siguiente emisora

```
"Oye Siri, emisora anterior en GymRadio"
```
→ Debe volver a la emisora anterior

```
"Oye Siri, pon favorito 1 en GymRadio"
```
→ Debe reproducir el Gym Favorite del slot 1

```
"Oye Siri, pausa GymRadio"
```
→ Debe pausar la reproducción

### 7️⃣ Probar Reconexión Automática
- [ ] Reproduce una emisora
- [ ] Activa el modo avión brevemente (2-3 segundos)
- [ ] Desactiva el modo avión
- [ ] **VERIFICAR**: El estado muestra "Reintentando (1)...", "Reintentando (2)..."
- [ ] **VERIFICAR**: Finalmente reconecta automáticamente

### 8️⃣ Probar Persistencia
- [ ] Reproduce una emisora
- [ ] Cierra la app completamente (desliza hacia arriba desde el app switcher)
- [ ] Vuelve a abrir la app
- [ ] **VERIFICAR**: La última emisora aparece seleccionada
- [ ] **VERIFICAR**: Si autoplay está activo, comienza a reproducir automáticamente
- [ ] **VERIFICAR**: El historial de recientes y los favoritos Gym se mantienen

---

## 🐛 Troubleshooting

### El audio no suena en background
- Verifica que Background Modes > Audio está activado en Xcode
- Verifica que hay audio activo ANTES de bloquear la pantalla
- Comprueba que el Ring/Silent switch no está en silencio

### Los controles de lock screen no aparecen
- Asegúrate de que la app está reproduciendo activamente
- Verifica que `MPNowPlayingInfoCenter` se está actualizando
- Prueba en un dispositivo físico (simulador tiene limitaciones)

### Siri no reconoce los comandos
- Ejecuta la app al menos una vez para registrar los Shortcuts
- Ve a Ajustes > Siri > Atajos de Apps > GymRadio
- Verifica que los atajos están listados
- Prueba con el nombre exacto "GymRadio" en el comando

### Las búsquedas fallan
- Verifica conexión a internet
- RadioBrowser puede tener caídas temporales
- Prueba buscar términos diferentes (país, género)

---

## 📁 Estructura del Proyecto

```
GymRadio/
├── GymRadioApp.swift          # Punto de entrada
├── Info.plist                  # Configuración (background modes)
├── Assets.xcassets/            # Iconos y colores
├── Models/
│   └── Station.swift          # Modelo de emisora
├── Services/
│   ├── RadioBrowserClient.swift   # Cliente API RadioBrowser
│   └── StationStorage.swift       # Persistencia local
├── Playback/
│   └── PlaybackManager.swift  # Gestor de reproducción
├── UI/
│   └── HomeView.swift         # Vista principal
└── Intents/
    └── AppIntents.swift       # Intents para Siri
```

---

## 📱 Requisitos

- iOS 17.0+
- iPhone (recomendado dispositivo físico para testing completo)
- Xcode 15.0+
- Conexión a internet para búsqueda de emisoras

---

¡Disfruta tu música en el gym! 💪🎵
