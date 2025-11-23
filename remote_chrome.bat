@echo off
setlocal ENABLEEXTENSIONS ENABLEDELAYEDEXPANSION

REM === Remote Chrome tunnel launcher (password + readiness check) ===
REM - Starts ssh in its own window so you can type the password.
REM - Waits until the local tunnel port is reachable before opening the browser.
REM - Uses a per-user known_hosts file cleared each run (redeploy-safe).

:: --------- EDIT THESE LINES ---------
set "SERVER_IP=YOUR_SERVER_IP"
set "SSH_USER=chrome"
set "LOCAL_PORT=6901"
set "WAIT_SECONDS=90"
:: ------------------------------------

set "REMOTE_PORT=%LOCAL_PORT%"
set "KNOWN_HOSTS=%USERPROFILE%\.kasm_known_hosts"

REM Locate ssh.exe (Windows OpenSSH) or fallback to PATH
set "SSH_EXE=%SystemRoot%\System32\OpenSSH\ssh.exe"
if not exist "%SSH_EXE%" set "SSH_EXE=ssh"

REM Clear our per-user known_hosts so host-key changes on redeploy never block you
if exist "%KNOWN_HOSTS%" del /f /q "%KNOWN_HOSTS%" >nul 2>&1

REM Start the SSH tunnel in its own window (you’ll be prompted for the password there)
start "Kasm Tunnel" "%SSH_EXE%" -N -T ^
  -L %LOCAL_PORT%:127.0.0.1:%REMOTE_PORT% ^
  -o "UserKnownHostsFile=%KNOWN_HOSTS%" ^
  -o StrictHostKeyChecking=accept-new ^
  -o ExitOnForwardFailure=yes ^
  -o ServerAliveInterval=60 ^
  -o ServerAliveCountMax=3 ^
  %SSH_USER%@%SERVER_IP%

REM ---- Wait until tunnel is reachable (or timeout) ----
set /a "elapsed=0"
echo Waiting for tunnel on 127.0.0.1:%LOCAL_PORT% (timeout %WAIT_SECONDS%s)...
:wait_loop
REM Use Windows PowerShell's Test-NetConnection to probe the local port
powershell -NoProfile -Command ^
  "$r=Test-NetConnection -ComputerName 127.0.0.1 -Port %LOCAL_PORT% -WarningAction SilentlyContinue; if($r.TcpTestSucceeded){exit 0}else{exit 1}"
if %ERRORLEVEL%==0 goto tunnel_ready

REM sleep 500ms and update elapsed every 2 loops (~1s)
ping -n 1 127.0.0.1 >nul
set /a elapsed+=1
if %elapsed% GEQ %WAIT_SECONDS% goto tunnel_timeout
goto wait_loop

:tunnel_ready
echo Tunnel is up. Launching browser...
start "" https://localhost:%LOCAL_PORT%/
goto eof

:tunnel_timeout
echo.
echo [ERROR] Tunnel didn't open within %WAIT_SECONDS% seconds.
echo - Make sure the "Kasm Tunnel" window is open and that you entered the password correctly.
echo - If it closed with an error, run this script again.
pause
goto eof

:eof
exit /b 0
