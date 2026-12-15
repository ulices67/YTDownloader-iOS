import json
import os
import re
import shutil
import tempfile
import urllib.parse
import urllib.request
from pathlib import Path

from fastapi import BackgroundTasks, FastAPI, HTTPException, Query
from fastapi.responses import FileResponse
import yt_dlp

app = FastAPI(title="YTDownloader iOS Backend")


def is_spotify_url(url: str) -> bool:
    lower = url.lower()
    return "open.spotify.com" in lower or "spotify.link" in lower or "spotify.com/track" in lower


def resolve_spotify_to_ytsearch(url: str) -> tuple[str, dict]:
    """Resolve a Spotify track URL to a ytsearch1 query using public metadata (no API key needed)."""
    title = ""
    artist = ""
    thumbnail = None

    # 1. Try Spotify oEmbed (fast, official, no auth)
    try:
        oembed_url = f"https://open.spotify.com/oembed?url={urllib.parse.quote(url, safe='')}"
        req = urllib.request.Request(oembed_url, headers={"User-Agent": "Mozilla/5.0"})
        with urllib.request.urlopen(req, timeout=10) as resp:
            data = json.loads(resp.read().decode("utf-8"))
            title = data.get("title", "").strip()
            thumbnail = data.get("thumbnail_url")
    except Exception:
        pass

    # 2. Try page HTML og:description to extract artist name if available
    try:
        req = urllib.request.Request(url, headers={"User-Agent": "Mozilla/5.0"})
        with urllib.request.urlopen(req, timeout=10) as resp:
            html = resp.read().decode("utf-8", errors="ignore")
            m_desc = re.search(r'<meta[^>]+property="og:description"[^>]+content="([^"]+)"', html)
            if m_desc:
                # Typically: "Artist · Song · Year"
                parts = [p.strip() for p in m_desc.group(1).split("·")]
                if parts:
                    artist = parts[0]
            if not title:
                m_title = re.search(r'<meta[^>]+property="og:title"[^>]+content="([^"]+)"', html)
                if m_title:
                    title = m_title.group(1).strip()
    except Exception:
        pass

    query = f"{artist} {title}".strip() if artist else title
    if not query:
        raise HTTPException(
            status_code=400,
            detail="No se pudo leer la canción de Spotify. Verifica que sea un enlace de canción válido.",
        )

    return f"ytsearch1:{query} audio", {
        "spotify_title": title or query,
        "spotify_artist": artist or "Spotify",
        "spotify_thumbnail": thumbnail,
    }


@app.get("/health")
def health():
    return {"status": "ok"}


@app.get("/api/info")
def get_video_info(url: str = Query(..., description="URL de YouTube o Spotify")):
    spotify_meta = None
    target = url
    if is_spotify_url(url):
        target, spotify_meta = resolve_spotify_to_ytsearch(url)

    ydl_opts = {
        "quiet": True,
        "no_warnings": True,
        "skip_download": True,
        "noplaylist": True,
    }
    try:
        with yt_dlp.YoutubeDL(ydl_opts) as ydl:
            info = ydl.extract_info(target, download=False)
            if "entries" in info and info["entries"]:
                info = info["entries"][0]

            return {
                "title": (spotify_meta["spotify_title"] if spotify_meta else None) or info.get("title", "Sin título"),
                "uploader": (spotify_meta["spotify_artist"] if spotify_meta else None) or info.get("uploader"),
                "duration": info.get("duration"),
                "thumbnail": (spotify_meta["spotify_thumbnail"] if spotify_meta else None) or info.get("thumbnail"),
            }
    except HTTPException:
        raise
    except Exception as exc:
        raise HTTPException(status_code=400, detail=f"No se pudo obtener la información: {exc}")


@app.get("/api/download")
def download_media(
    background_tasks: BackgroundTasks,
    url: str = Query(..., description="URL de YouTube o Spotify"),
    format: str = Query("mp3", pattern="^(mp3|mp4)$"),
    quality: str = Query("192"),
):
    target = url
    if is_spotify_url(url):
        target, _ = resolve_spotify_to_ytsearch(url)

    temp_dir = tempfile.mkdtemp(prefix="ytdl_")
    output_template = os.path.join(temp_dir, "%(title).80s.%(ext)s")

    if format == "mp3":
        ydl_opts = {
            "format": "bestaudio/best",
            "outtmpl": output_template,
            "noplaylist": True,
            "quiet": True,
            "postprocessors": [
                {
                    "key": "FFmpegExtractAudio",
                    "preferredcodec": "mp3",
                    "preferredquality": quality if quality in {"320", "192", "128"} else "192",
                }
            ],
        }
        media_type = "audio/mpeg"
    else:
        max_height = quality if quality in {"1080", "720", "480"} else "720"
        ydl_opts = {
            "format": f"bestvideo[height<={max_height}][ext=mp4]+bestaudio[ext=m4a]/best[height<={max_height}][ext=mp4]/best",
            "merge_output_format": "mp4",
            "outtmpl": output_template,
            "noplaylist": True,
            "quiet": True,
        }
        media_type = "video/mp4"

    try:
        with yt_dlp.YoutubeDL(ydl_opts) as ydl:
            ydl.download([target])

        files = list(Path(temp_dir).glob(f"*.{format}"))
        if not files:
            files = [p for p in Path(temp_dir).iterdir() if p.is_file()]
        if not files:
            raise HTTPException(status_code=500, detail="No se generó el archivo descargado.")

        file_path = files[0]
        background_tasks.add_task(shutil.rmtree, temp_dir, True)
        return FileResponse(
            path=str(file_path),
            media_type=media_type,
            filename=file_path.name,
        )
    except HTTPException:
        shutil.rmtree(temp_dir, ignore_errors=True)
        raise
    except Exception as exc:
        shutil.rmtree(temp_dir, ignore_errors=True)
        raise HTTPException(status_code=400, detail=f"Error al descargar: {exc}")
