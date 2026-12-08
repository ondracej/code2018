@echo off
setlocal enabledelayedexpansion
:: ======================================================================
:: keptFrames.bat
:: For every ORIGINAL .avi, logs which frames ffmpeg's mpdecimate keeps.
:: Uses the same filter as the student's decimation script, so the n-th
:: line of the log = the n-th frame of the *_edit.avi = the n-th frame of
:: the SLEAP .h5. Writes <video name>_kept.txt next to each original video.
:: Nothing is re-encoded (output goes to null), so this is fast.
::
:: Use the same ffmpeg version as for the original decimation if possible.
:: The MATLAB code checks that the number of kept frames equals the number
:: of frames in the matching .h5 file.
:: ======================================================================

:: ==================== CONFIGURATION ====================
set "INPUT_DIR=G:\Tadpoles\10Tadpoles_Grp4-Perturbation\10-Tadpoles_20190731_15-27\Videos"
set "SKIP_DIR=G:\Tadpoles\10Tadpoles_Grp4-Perturbation\10-Tadpoles_20190731_15-27\Videos\Cleaned"
:: =======================================================

for /r "%INPUT_DIR%" %%F in (*.avi) do (
    set "FILE_PATH=%%~dpF"
    echo !FILE_PATH! | find /i "%SKIP_DIR%" >nul
    if errorlevel 1 (
        echo Logging kept frames: %%~nxF
        ffmpeg -hide_banner -nostats -i "%%F" -vf "mpdecimate,showinfo" -map 0:v -f null - 2> "%%~dpnF_kept.txt"
    )
)

echo Done.
pause
