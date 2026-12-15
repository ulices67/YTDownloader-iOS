# YTDownloader para iPhone (SwiftUI + Backend `yt-dlp`)

Proyecto nativo de **iOS (SwiftUI, iOS 17+)** para descargar videos de YouTube en **MP3 (audio)** y **MP4 (video)**, reproducirlos en el iPhone y compartirlos o guardarlos en la app **Archivos**.

> **Nota técnica:** iOS no permite ejecutar binarios externos como `yt-dlp` y `ffmpeg` directamente dentro del sandbox de una app. Por eso el proyecto incluye:
> 1. `ios/` — La app nativa de iPhone en **SwiftUI**.
> 2. `server/` — Un servidor ligero en **Python (FastAPI + yt-dlp)** que puedes correr en tu PC con Windows o Mac en la misma red Wi-Fi.

---

## 1. Levantar el servidor (Windows o Mac)

Requiere **Python 3.10+** y **FFmpeg** instalado en el sistema (`winget install Gyan.FFmpeg` en Windows o `brew install ffmpeg` en Mac).

```bash
cd server
pip install -r requirements.txt
uvicorn main:app --host 0.0.0.0 --port 8000
```

Obtén la IP local de tu PC (`ipconfig` en Windows, busca `Dirección IPv4`, ej. `192.168.1.15`). Tu servidor quedará disponible en `http://192.168.1.15:8000`.

---

## 2. Compilar e instalar la app en tu iPhone (Mac + Xcode)

1. Abre **Xcode** (versión 15 o superior) y crea un nuevo proyecto: **iOS → App** (Interface: **SwiftUI**, Language: **Swift**, Deployment Target: **iOS 17.0+**).
2. Reemplaza el archivo `@main` generado por `ios/YTDownloaderApp.swift` y arrastra las carpetas `Models/`, `Services/`, `ViewModels/` y `Views/` dentro del proyecto en Xcode (marcando *Copy items if needed*).
3. Agrega las claves de `ios/Info.plist` a la pestaña **Info** de tu target en Xcode:
   - `App Transport Security Settings → Allow Local Networking = YES` (para conectar con tu PC por HTTP local).
   - `Application supports iTunes file sharing = YES` y `Supports opening documents in place = YES` (para que tus MP3 y MP4 aparezcan en la app **Archivos** del iPhone).
4. Conecta tu iPhone por cable, selecciona tu dispositivo en Xcode y presiona **Run (⌘R)**.
5. En la app, ve a la pestaña **Ajustes**, escribe la URL de tu servidor (ej. `http://192.168.1.15:8000`) y toca **Probar conexión**.
