#!/bin/bash
#
# Apache Superset 5.0.0 - Скрипт локальной разработки (Full Stack)
# Запускает backend Flask + frontend webpack dev server с hot-reload
#

set -e

# Цвета для вывода
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
CYAN='\033[0;36m'
MAGENTA='\033[0;35m'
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

print_error() {
    echo -e "${RED}[ERROR]${NC} $1"
}

print_header() {
    echo -e "${MAGENTA}$1${NC}"
}

# Баннер
echo "================================================================="
print_header "   Apache Superset 5.0.0 - Development Mode (Hot-Reload)"
echo "================================================================="
echo ""

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
FRONTEND_DIR="$SCRIPT_DIR/superset-frontend"
CONFIG_PATH="$HOME/.superset/superset_config.py"
LOG_DIR="$HOME/.superset/logs"
BACKEND_PORT=8088
FRONTEND_PORT=9000

# Создание директории для логов
mkdir -p "$LOG_DIR"

# ===========================
# 1. Проверка Node.js версии
# ===========================
print_header "Шаг 1: Проверка Node.js"

REQUIRED_NODE_VERSION="20.16.0"

if ! command -v node &> /dev/null; then
    print_error "Node.js не установлен!"
    print_info "Установите Node.js v${REQUIRED_NODE_VERSION} используя nvm:"
    print_info "  curl -o- https://raw.githubusercontent.com/nvm-sh/nvm/v0.39.0/install.sh | bash"
    print_info "  nvm install ${REQUIRED_NODE_VERSION}"
    exit 1
fi

CURRENT_NODE_VERSION=$(node -v | sed 's/v//')
print_info "Текущая версия Node.js: $CURRENT_NODE_VERSION"

if [ "$CURRENT_NODE_VERSION" != "$REQUIRED_NODE_VERSION" ]; then
    print_warning "Требуется Node.js v${REQUIRED_NODE_VERSION}, текущая: v${CURRENT_NODE_VERSION}"

    if command -v nvm &> /dev/null; then
        print_info "Переключаюсь на Node.js v${REQUIRED_NODE_VERSION} через nvm..."
        export NVM_DIR="$HOME/.nvm"
        [ -s "$NVM_DIR/nvm.sh" ] && \. "$NVM_DIR/nvm.sh"
        nvm use ${REQUIRED_NODE_VERSION} || nvm install ${REQUIRED_NODE_VERSION}
    else
        print_warning "nvm не найден. Продолжаю с текущей версией, но могут быть проблемы."
        read -p "Продолжить? (y/n): " -n 1 -r
        echo
        if [[ ! $REPLY =~ ^[Yy]$ ]]; then
            exit 1
        fi
    fi
fi

print_success "Node.js версия корректна"

# ===========================
# 2. Проверка npm зависимостей
# ===========================
print_header "Шаг 2: Проверка frontend зависимостей"

if [ ! -d "$FRONTEND_DIR/node_modules" ]; then
    print_warning "Frontend зависимости не установлены"
    print_info "Устанавливаю зависимости (это может занять несколько минут)..."
    cd "$FRONTEND_DIR"
    npm ci
    print_success "Зависимости установлены"
else
    print_info "Frontend зависимости уже установлены"
    print_info "Для переустановки: cd $FRONTEND_DIR && rm -rf node_modules && npm ci"
fi

# ===========================
# 3. Проверка конфигурации
# ===========================
print_header "Шаг 3: Проверка конфигурации Superset"

if [ ! -f "$CONFIG_PATH" ]; then
    print_error "Конфигурация не найдена: $CONFIG_PATH"
    print_info "Запустите ./setup_superset.sh для первоначальной настройки"
    exit 1
fi

print_success "Конфигурация найдена"

# ===========================
# 4. Проверка портов
# ===========================
print_header "Шаг 4: Проверка портов"

if lsof -Pi :$BACKEND_PORT -sTCP:LISTEN -t >/dev/null 2>&1; then
    print_warning "Порт $BACKEND_PORT уже занят!"
    print_info "Используйте ./stop_superset.sh для остановки"
    exit 1
fi

if lsof -Pi :$FRONTEND_PORT -sTCP:LISTEN -t >/dev/null 2>&1; then
    print_warning "Порт $FRONTEND_PORT уже занят!"
    FRONTEND_PID=$(lsof -Pi :$FRONTEND_PORT -sTCP:LISTEN -t)
    print_info "Останавливаю процесс на порту $FRONTEND_PORT (PID: $FRONTEND_PID)..."
    kill $FRONTEND_PID || kill -9 $FRONTEND_PID
    sleep 2
fi

print_success "Порты свободны"

# ===========================
# 5. Запуск Backend
# ===========================
print_header "Шаг 5: Запуск Backend Flask сервера"

export SUPERSET_CONFIG_PATH="$CONFIG_PATH"
export FLASK_ENV=development

BACKEND_LOG="$LOG_DIR/backend_$(date +%Y%m%d_%H%M%S).log"

print_info "Запуск Flask на порту $BACKEND_PORT..."
nohup superset run -p $BACKEND_PORT --with-threads --reload --debugger --debug > "$BACKEND_LOG" 2>&1 &
BACKEND_PID=$!

# Сохранить PID
echo $BACKEND_PID > "$HOME/.superset/backend.pid"

# Ждем запуска backend
print_info "Ожидание запуска backend (5 секунд)..."
sleep 5

if ! ps -p $BACKEND_PID > /dev/null 2>&1; then
    print_error "Backend не запустился! Проверьте логи: $BACKEND_LOG"
    exit 1
fi

print_success "Backend запущен (PID: $BACKEND_PID)"
print_info "Backend логи: $BACKEND_LOG"

# ===========================
# 6. Запуск Frontend Dev Server
# ===========================
print_header "Шаг 6: Запуск Frontend Webpack Dev Server"

cd "$FRONTEND_DIR"

FRONTEND_LOG="$LOG_DIR/frontend_$(date +%Y%m%d_%H%M%S).log"

print_info "Запуск webpack dev server на порту $FRONTEND_PORT..."
print_info "Это может занять 30-60 секунд при первом запуске..."

# Запуск в фоне с перенаправлением вывода
nohup npm run dev-server -- --port=$FRONTEND_PORT > "$FRONTEND_LOG" 2>&1 &
FRONTEND_PID=$!

# Сохранить PID
echo $FRONTEND_PID > "$HOME/.superset/frontend.pid"

# Ждем запуска frontend (webpack компиляция занимает время)
print_info "Компиляция webpack (ждем 30 секунд)..."
sleep 30

if ! ps -p $FRONTEND_PID > /dev/null 2>&1; then
    print_error "Frontend не запустился! Проверьте логи: $FRONTEND_LOG"
    print_info "Останавливаю backend..."
    kill $BACKEND_PID 2>/dev/null || true
    exit 1
fi

print_success "Frontend dev server запущен (PID: $FRONTEND_PID)"
print_info "Frontend логи: $FRONTEND_LOG"

# ===========================
# 7. Итоговое сообщение
# ===========================
echo ""
echo "================================================================="
print_success "  Development окружение запущено успешно!"
echo "================================================================="
echo ""
print_header "🚀 Доступ к приложению:"
echo -e "   ${CYAN}http://localhost:$FRONTEND_PORT${NC}"
echo ""
print_header "📝 Учетные данные:"
echo -e "   Username: ${YELLOW}admin${NC}"
echo -e "   Password: ${YELLOW}admin${NC}"
echo ""
print_header "⚡ Hot-Reload:"
echo "   ✓ Frontend изменения обновляются автоматически"
echo "   ✓ Backend изменения перезапускают Flask автоматически"
echo ""
print_header "📂 Редактируйте код:"
echo "   Frontend:  $FRONTEND_DIR/src/"
echo "   Plugins:   $FRONTEND_DIR/plugins/"
echo "   Backend:   $SCRIPT_DIR/superset/"
echo ""
print_header "📊 Логи:"
echo "   Backend:   tail -f $BACKEND_LOG"
echo "   Frontend:  tail -f $FRONTEND_LOG"
echo ""
print_header "🛑 Остановка:"
echo "   ./stop_dev.sh  или  Ctrl+C (если запущено на переднем плане)"
echo ""
print_header "🔧 Backend API (прямой доступ):"
echo "   http://localhost:$BACKEND_PORT"
echo ""
echo "================================================================="
echo ""
print_info "Webpack dev server готов к работе!"
print_info "Откройте http://localhost:$FRONTEND_PORT в браузере"
echo ""

# Опция: следить за логами
read -p "Показать логи frontend в реальном времени? (y/n): " -n 1 -r
echo
if [[ $REPLY =~ ^[Yy]$ ]]; then
    print_info "Нажмите Ctrl+C для выхода из просмотра логов (серверы продолжат работу)"
    tail -f "$FRONTEND_LOG"
fi
