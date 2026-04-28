@echo off
echo ============================================
echo   FLASH SALE - Space-Based Architecture
echo   Starting all services...
echo ============================================
echo.

echo [1/6] Starting Redis Data Grid (make sure Redis is running on port 6379)
echo.

echo [2/6] Seeding Data Grid with products...
cd /d %~dp0
node seed-redis.js
echo.

echo [3/6] Starting Processing Units...
echo.

echo Starting PU1 - Product (port 8081)...
start "PU1-Product" cmd /k "cd /d %~dp0pu1-product && node index.js"

echo Starting PU2 - Cart (port 8082)...
start "PU2-Cart" cmd /k "cd /d %~dp0pu2-cart && node index.js"

echo Starting PU3 - Order (port 8083)...
start "PU3-Order" cmd /k "cd /d %~dp0pu3-order && node index.js"

echo Starting PU4 - Inventory (port 8084)...
start "PU4-Inventory" cmd /k "cd /d %~dp0pu4-inventory && node index.js"

timeout /t 2 /nobreak > nul

echo [4/6] Starting API Gateway (port 8080)...
start "Gateway" cmd /k "cd /d %~dp0gateway && node index.js"

timeout /t 2 /nobreak > nul

echo [5/6] Starting Frontend (port 5173)...
start "Frontend" cmd /k "cd /d %~dp0frontend && npm run dev"

echo.
echo ============================================
echo   All services started!
echo   Frontend:       http://localhost:5173
echo   API Gateway:    http://localhost:8080
echo   PU1 Product:    http://localhost:8081
echo   PU2 Cart:       http://localhost:8082
echo   PU3 Order:      http://localhost:8083
echo   PU4 Inventory:  http://localhost:8084
echo   Redis:          localhost:6379
echo ============================================
echo.
echo   Frontend calls Gateway (8080)
echo   Gateway routes to PU1/PU2/PU3/PU4
echo   All PUs read/write Redis (Data Grid)
echo ============================================
pause
