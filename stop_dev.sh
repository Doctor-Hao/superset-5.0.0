#!/bin/bash
#
# Apache Superset 5.0.0 - Остановка Development окружения
# Останавлив

ает backend Flask и frontend webpack dev server
#

# Цвета
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
NC='\033[0m'

print_info() {
    echo -e "${BLUE}[INFO]${NC} $1"
}

print_success() {
    echo -e "${GREEN}[SUCCESS]${NC} $1"
}

print_warning() {
    echo -e "${YELLOW}[WARNING]${NC} $1"
}

echo "=================================================="
echo "   Остановка Development окружения"
echo "=================================================="
echo ""

STOPPED=0

# Остановка Backend
BACKEND_PID_FILE="$HOME/.superset/backend.pid"
if [ -f "$BACKEND_PID_FILE" ]; then
    BACKEND_PID=$(cat "$BACKEND_PID_FILE")
    if ps -p $BACKEND_PID > /dev/null 2>&1; then
        print_info "Остановка Backend (PID: $BACKEND_PID)..."
        kill $BACKEND_PID
        sleep 2
        if ps -p $BACKEND_PID > /dev/null 2>&1; then
            kill -9 $BACKEND_PID
        fi
        print_success "Backend остановлен"
        STOPPED=1
    fi
    rm -f "$BACKEND_PID_FILE"
fi

# Остановка Frontend
FRONTEND_PID_FILE="$HOME/.superset/frontend.pid"
if [ -f "$FRONTEND_PID_FILE" ]; then
    FRONTEND_PID=$(cat "$FRONTEND_PID_FILE")
    if ps -p $FRONTEND_PID > /dev/null 2>&1; then
        print_info "Остановка Frontend (PID: $FRONTEND_PID)..."
        kill $FRONTEND_PID
        sleep 2
        if ps -p $FRONTEND_PID > /dev/null 2>&1; then
            kill -9 $FRONTEND_PID
        fi
        print_success "Frontend остановлен"
        STOPPED=1
    fi
    rm -f "$FRONTEND_PID_FILE"
fi

# Проверка процессов webpack и npm
WEBPACK_PIDS=$(pgrep -f "webpack" || true)
if [ -n "$WEBPACK_PIDS" ]; then
    print_info "Найдены webpack процессы: $WEBPACK_PIDS"
    for PID in $WEBPACK_PIDS; do
        kill $PID 2>/dev/null || true
    done
    STOPPED=1
fi

NPM_PIDS=$(pgrep -f "npm run dev-server" || true)
if [ -n "$NPM_PIDS" ]; then
    print_info "Найдены npm процессы: $NPM_PIDS"
    for PID in $NPM_PIDS; do
        kill $PID 2>/dev/null || true
    done
    STOPPED=1
fi

# Проверка портов
for PORT in 8088 9000; do
    if lsof -Pi :$PORT -sTCP:LISTEN -t >/dev/null 2>&1; then
        PID=$(lsof -Pi :$PORT -sTCP:LISTEN -t)
        print_warning "Порт $PORT занят (PID: $PID), останавливаю..."
        kill $PID 2>/dev/null || kill -9 $PID 2>/dev/null || true
        STOPPED=1
    fi
done

echo ""
if [ $STOPPED -eq 1 ]; then
    print_success "Development окружение остановлено"
else
    print_info "Development окружение не было запущено"
fi
echo ""
