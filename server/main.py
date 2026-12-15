import os
import shutil
import tempfile
from pathlib import Path

from fastapi import BackgroundTasks, FastAPI, HTTPException, Query
from fastapi.responses import FileResponse
import yt_dlp

app = FastAPI(title="YTDownloader iOS Backend")


@app.get("/health")
def health():
    return {"status": "ok"}


@app.get("/api/info")
def get_video_info(url: str = Query(..., description="URL de YouTube")):
    ydl_opts = {
        "quiet": True,
        "no_warnings": True,
        "skip_download": True,
        "noplaylist": True,
    }
    try:
        with yt_dlp.YoutubeDL(ydl_opts) as ydl:
            info = ydl.extract_info(url, download=False)
            return {
                "title": info.get("title", "Sin título"),
                "uploader": info.get("uploader"),
                "duration": info.get("duration"),
                "thumbnail": info.get("thumbnail"),
            }
    except Exception as exc:
        raise HTTPException(status_code=400, detail=f"No se pudo obtener la información: {exc}")


@app.get("/api/download")
def download_media(
    background_tasks: BackgroundTasks,
    url: str = Query(..., description="URL de YouTube"),
    format: str = Query("mp3", pattern="^(mp3|mp4)$"),
    quality: str = Query("192"),
):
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
            ydl.download([url])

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
