@echo off
chcp 65001 >nul
cd /d "%~dp0"
echo ==========================================
echo  Dice A Million LAN Relay Server (Port 7777)
echo ==========================================
python -c "import socket; s=socket.socket(socket.AF_INET,socket.SOCK_DGRAM); s.connect(('10.255.255.255',1)); print('  本机局域网 IP (填进游戏 LAN IP):', s.getsockname()[0]); s.close()" 2>nul
echo.
python server.py
pause
