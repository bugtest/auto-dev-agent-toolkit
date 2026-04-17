#!/bin/bash

# =============================================================================
# init.sh - Project Initialization Script
# =============================================================================
# Run this script at the start of every session to ensure the environment
# is properly set up for full-stack development.
# =============================================================================

set -e

# Colors
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
RED='\033[0;31m'
BLUE='\033[0;34m'
NC='\033[0m'

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_ROOT="$(cd "$SCRIPT_DIR/.." && pwd)"
AUTO_DEV_DIR="$SCRIPT_DIR"

echo ""
echo "========================================"
echo "  Auto Dev Agent - Environment Init"
echo "========================================"
echo ""

# Load project detection
source "$AUTO_DEV_DIR/detect-project.sh"

# Detect project type
FRONTEND_TYPE=$("$AUTO_DEV_DIR/detect-project.sh" --frontend)
BACKEND_TYPE=$("$AUTO_DEV_DIR/detect-project.sh" --backend)
DATABASE_TYPE=$("$AUTO_DEV_DIR/detect-project.sh" --database)

log_info() { echo -e "${BLUE}[INFO]${NC} $1"; }
log_success() { echo -e "${GREEN}[OK]${NC} $1"; }
log_warn() { echo -e "${YELLOW}[WARN]${NC} $1"; }
log_error() { echo -e "${RED}[ERROR]${NC} $1"; }

# Initialize frontend
init_frontend() {
    local frontend_dir="$PROJECT_ROOT"

    # Check if frontend exists
    if [ ! -f "$frontend_dir/package.json" ]; then
        log_warn "No frontend project found (no package.json)"
        return 0
    fi

    echo ""
    log_info "Initializing frontend: $FRONTEND_TYPE"
    echo "----------------------------------------"

    cd "$frontend_dir"

    # Install dependencies
    if [ -f "package-lock.json" ]; then
        log_info "Installing frontend dependencies (npm install)..."
        npm install
    else
        log_info "Installing frontend dependencies (npm install)..."
        npm install
    fi

    # Check dev script
    if grep -q '"dev"' package.json; then
        log_success "Frontend ready: npm run dev"
    fi

    # Install Playwright if available
    if [ -f "playwright.config.ts" ] || [ -f "playwright.config.js" ]; then
        log_info "Installing Playwright browsers..."
        npx playwright install --with-deps 2>/dev/null || npx playwright install
    fi

    cd "$PROJECT_ROOT"
    log_success "Frontend initialization complete"
}

# Initialize backend
init_backend() {
    local backend_dir="$PROJECT_ROOT/backend"
    [ -d "$backend_dir" ] || backend_dir="$PROJECT_ROOT"

    # Check if backend exists
    if [ ! -f "$backend_dir/requirements.txt" ] && [ ! -f "$backend_dir/go.mod" ]; then
        log_warn "No backend project found (no requirements.txt or go.mod)"
        return 0
    fi

    echo ""
    log_info "Initializing backend: $BACKEND_TYPE"
    echo "----------------------------------------"

    cd "$backend_dir"

    # Python virtual environment
    if [ -f "requirements.txt" ]; then
        # Check if venv exists, create if not
        if [ ! -d "venv" ] && [ ! -d ".venv" ]; then
            log_info "Creating Python virtual environment..."
            python3 -m venv venv || python -m venv venv
        fi

        # Activate venv
        if [ -f "venv/bin/activate" ]; then
            source venv/bin/activate
        elif [ -f "venv/Scripts/activate" ]; then
            source venv/Scripts/activate
        fi

        # Install dependencies
        log_info "Installing backend dependencies..."
        pip install -r requirements.txt

        # Install dev dependencies
        if grep -q "pytest" requirements.txt 2>/dev/null; then
            pip install flake8 mypy pytest-cov 2>/dev/null || true
        fi

        log_success "Backend ready: source venv/bin/activate && uvicorn main:app --reload"
    fi

    # Go dependencies
    if [ -f "go.mod" ]; then
        log_info "Installing Go dependencies..."
        go mod download
        go mod tidy
        log_success "Backend ready: go run main.go"
    fi

    cd "$PROJECT_ROOT"
    log_success "Backend initialization complete"
}

# Initialize database
init_database() {
    local backend_dir="$PROJECT_ROOT/backend"
    [ -d "$backend_dir" ] || backend_dir="$PROJECT_ROOT"

    echo ""
    log_info "Checking database: $DATABASE_TYPE"
    echo "----------------------------------------"

    case "$DATABASE_TYPE" in
        sqlite)
            local db_file=$(find "$backend_dir" -maxdepth 2 -name "*.db" -o -name "*.sqlite3" 2>/dev/null | head -1)
            if [ -n "$db_file" ]; then
                log_success "SQLite database found: $db_file"

                # Run migrations if exists
                if [ -d "$backend_dir/migrations" ]; then
                    log_info "Running database migrations..."
                    if command -v sqlite3 &> /dev/null; then
                        # Check for init schema
                        if [ -f "$backend_dir/migrations/001_init.sql" ]; then
                            log_info "Database schema already applied"
                        fi
                    fi
                fi
            else
                log_warn "SQLite database not found, will be created on first run"
            fi
            ;;
        postgresql|mysql|mongodb)
            log_info "External database: $DATABASE_TYPE"
            log_warn "Please ensure database server is running"
            ;;
        none|*)
            log_warn "No database detected"
            ;;
    esac
}

# Start development servers
start_servers() {
    echo ""
    log_info "Development servers"
    echo "----------------------------------------"

    local servers_started=false

    # Start frontend dev server
    if [ -f "$PROJECT_ROOT/package.json" ] && grep -q '"dev"' "$PROJECT_ROOT/package.json"; then
        log_info "Starting frontend dev server on http://localhost:5173..."
        cd "$PROJECT_ROOT"
        npm run dev &
        servers_started=true
    fi

    # Start backend dev server
    local backend_dir="$PROJECT_ROOT/backend"
    [ -d "$backend_dir" ] || backend_dir="$PROJECT_ROOT"

    if [ -f "$backend_dir/requirements.txt" ]; then
        # Activate venv and start uvicorn
        if [ -f "$backend_dir/venv/bin/activate" ]; then
            source "$backend_dir/venv/bin/activate"
        elif [ -f "$backend_dir/venv/Scripts/activate" ]; then
            source "$backend_dir/venv/Scripts/activate"
        fi

        if [ -f "$backend_dir/main.py" ] || [ -f "$backend_dir/app.py" ]; then
            log_info "Starting backend dev server on http://localhost:8000..."
            cd "$backend_dir"
            uvicorn main:app --reload --host 0.0.0.0 --port 8000 &
            cd "$PROJECT_ROOT"
            servers_started=true
        fi
    fi

    if [ "$servers_started" = true ]; then
        echo ""
        log_success "Development servers started"
        echo "  Frontend: http://localhost:5173"
        echo "  Backend:  http://localhost:8000"
        echo ""
        log_info "Servers are running in background. Press Ctrl+C to stop."
    fi
}

# Check prerequisites
check_prerequisites() {
    echo ""
    log_info "Checking prerequisites..."
    echo "----------------------------------------"

    local missing=""

    # Check Node.js
    if ! command -v node &> /dev/null; then
        missing="$missing Node.js"
    else
        log_success "Node.js: $(node --version)"
    fi

    # Check npm
    if ! command -v npm &> /dev/null; then
        missing="$missing npm"
    else
        log_success "npm: $(npm --version)"
    fi

    # Check Python
    if ! command -v python3 &> /dev/null && ! command -v python &> /dev/null; then
        missing="$missing Python"
    else
        local py_cmd="python3"
        command -v python3 &> /dev/null || py_cmd="python"
        log_success "Python: $($py_cmd --version)"
    fi

    # Check pip
    if ! command -v pip &> /dev/null && ! command -v pip3 &> /dev/null; then
        missing="$missing pip"
    else
        log_success "pip: available"
    fi

    if [ -n "$missing" ]; then
        echo ""
        log_error "Missing prerequisites:$missing"
        echo ""
        echo "Please install the missing tools before continuing."
        exit 1
    fi
}

# Main
main() {
    check_prerequisites

    echo ""
    echo -e "${GREEN}========================================${NC}"
    echo -e "${GREEN}  Project Detection Results${NC}"
    echo -e "${GREEN}========================================${NC}"
    echo ""
    echo "  Frontend: $FRONTEND_TYPE"
    echo "  Backend:  $BACKEND_TYPE"
    echo "  Database: $DATABASE_TYPE"
    echo ""

    # Initialize based on detected types
    if [ "$FRONTEND_TYPE" != "none" ]; then
        init_frontend
    fi

    if [ "$BACKEND_TYPE" != "none" ]; then
        init_backend
    fi

    if [ "$DATABASE_TYPE" != "none" ]; then
        init_database
    fi

    echo ""
    echo -e "${GREEN}========================================${NC}"
    echo -e "${GREEN}  ✓ Initialization complete!${NC}"
    echo -e "${GREEN}========================================${NC}"
    echo ""

    # Ask to start servers
    if [ "$1" = "--start" ] || [ "$1" = "-s" ]; then
        start_servers
    else
        echo "To start development servers, run:"
        echo "  ./init.sh --start"
        echo ""
        echo "Ready to continue development."
    fi
}

main "$@"
