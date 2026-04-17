#!/bin/bash

# =============================================================================
# test-runner.sh - Mixed Test Runner
# =============================================================================
# Runs tests based on detected project type:
# - Frontend: npm run lint, npm run build, Playwright tests
# - Backend: flake8, pytest, mypy
# - Or run all tests for full-stack projects
# =============================================================================

set -e

# Colors
GREEN='\033[0;32m'
RED='\033[0;31m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
NC='\033[0m'

# Project root
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_ROOT="$(cd "$SCRIPT_DIR/.." && pwd)"
AUTO_DEV_DIR="$SCRIPT_DIR"

# Detect project type
FRONTEND_TYPE=$("$AUTO_DEV_DIR/detect-project.sh" --frontend)
BACKEND_TYPE=$("$AUTO_DEV_DIR/detect-project.sh" --backend)
DATABASE_TYPE=$("$AUTO_DEV_DIR/detect-project.sh" --database)
HAS_FRONTEND=false
HAS_BACKEND=false
HAS_DATABASE=false
[ "$FRONTEND_TYPE" != "none" ] && HAS_FRONTEND=true
[ "$BACKEND_TYPE" != "none" ] && HAS_BACKEND=true
[ "$DATABASE_TYPE" != "none" ] && HAS_DATABASE=true

# Test results
TESTS_PASSED=0
TESTS_FAILED=0

# Logging functions
log_info() { echo -e "${BLUE}[INFO]${NC} $1"; }
log_success() { echo -e "${GREEN}[PASS]${NC} $1"; }
log_error() { echo -e "${RED}[FAIL]${NC} $1"; }
log_warn() { echo -e "${YELLOW}[WARN]${NC} $1"; }

# Run frontend tests
run_frontend_tests() {
    local frontend_dir="$PROJECT_ROOT"

    # Check if frontend exists
    if [ ! -f "$frontend_dir/package.json" ]; then
        log_warn "No frontend project found, skipping frontend tests"
        return 0
    fi

    cd "$frontend_dir"

    log_info "Running frontend tests..."

    # Install dependencies if needed
    if [ ! -d "node_modules" ]; then
        log_info "Installing frontend dependencies..."
        npm install
    fi

    # Run lint
    if [ -f "package.json" ] && grep -q '"lint"' package.json 2>/dev/null; then
        log_info "Running npm run lint..."
        if npm run lint; then
            log_success "Frontend lint passed"
            ((TESTS_PASSED++))
        else
            log_error "Frontend lint failed"
            ((TESTS_FAILED++))
        fi
    fi

    # Run build
    if [ -f "package.json" ] && grep -q '"build"' package.json 2>/dev/null; then
        log_info "Running npm run build..."
        if npm run build; then
            log_success "Frontend build passed"
            ((TESTS_PASSED++))
        else
            log_error "Frontend build failed"
            ((TESTS_FAILED++))
        fi
    fi

    # Run unit tests
    if [ -f "package.json" ] && grep -q '"test"' package.json 2>/dev/null; then
        log_info "Running npm test..."
        if npm test 2>&1 | tee /tmp/frontend-test-output.txt; then
            log_success "Frontend tests passed"
            ((TESTS_PASSED++))
        else
            log_error "Frontend tests failed"
            ((TESTS_FAILED++))
        fi
    fi

    # Run Playwright tests if available
    if [ -f "playwright.config.ts" ] || [ -f "playwright.config.js" ]; then
        log_info "Running Playwright tests..."
        if npx playwright test 2>&1 | tee /tmp/playwright-test-output.txt; then
            log_success "Playwright tests passed"
            ((TESTS_PASSED++))
        else
            log_error "Playwright tests failed"
            ((TESTS_FAILED++))
        fi
    fi

    cd "$PROJECT_ROOT"
}

# Run backend tests
run_backend_tests() {
    local backend_dir="$PROJECT_ROOT/backend"
    [ -d "$backend_dir" ] || backend_dir="$PROJECT_ROOT"

    # Check if backend exists
    if [ ! -f "$backend_dir/requirements.txt" ] && [ ! -f "$backend_dir/go.mod" ]; then
        log_warn "No backend project found, skipping backend tests"
        return 0
    fi

    cd "$backend_dir"

    log_info "Running backend tests..."

    # Python tests
    if [ -f "requirements.txt" ]; then
        # Install dependencies if needed
        log_info "Checking Python dependencies..."
        pip install -q -r requirements.txt 2>/dev/null || true

        # Run flake8
        if command -v flake8 &> /dev/null; then
            log_info "Running flake8..."
            if flake8 . --count --select=E9,F63,F7,F82 --show-source --statistics 2>&1 | tee /tmp/flake8-output.txt; then
                log_success "Flake8 passed"
                ((TESTS_PASSED++))
            else
                log_error "Flake8 found issues"
                ((TESTS_FAILED++))
            fi
        fi

        # Run mypy
        if command -v mypy &> /dev/null; then
            log_info "Running mypy..."
            if mypy . --ignore-missing-imports 2>&1 | tee /tmp/mypy-output.txt; then
                log_success "Mypy passed"
                ((TESTS_PASSED++))
            else
                log_warn "Mypy found some issues"
                ((TESTS_FAILED++))
            fi
        fi

        # Run pytest
        if [ -d "tests" ] || [ -f "test_*.py" ] || [ -f "*_test.py" ]; then
            log_info "Running pytest..."
            if pytest -v 2>&1 | tee /tmp/pytest-output.txt; then
                log_success "Pytest passed"
                ((TESTS_PASSED++))
            else
                log_error "Pytest failed"
                ((TESTS_FAILED++))
            fi
        fi
    fi

    # Go tests
    if [ -f "go.mod" ]; then
        if command -v go &> /dev/null; then
            log_info "Running Go tests..."
            if go test -v ./... 2>&1 | tee /tmp/go-test-output.txt; then
                log_success "Go tests passed"
                ((TESTS_PASSED++))
            else
                log_error "Go tests failed"
                ((TESTS_FAILED++))
            fi
        fi
    fi

    cd "$PROJECT_ROOT"
}

# Run database tests
run_database_tests() {
    local backend_dir="$PROJECT_ROOT/backend"
    [ -d "$backend_dir" ] || backend_dir="$PROJECT_ROOT"

    log_info "Checking database..."

    # SQLite integrity check
    if [ -f "$backend_dir/"*.db ] || [ -f "$backend_dir/data/"*.db ]; then
        local db_file=$(find "$backend_dir" -maxdepth 2 -name "*.db" -o -name "*.sqlite3" 2>/dev/null | head -1)
        if [ -n "$db_file" ]; then
            log_info "Checking SQLite database integrity: $db_file"
            if command -v sqlite3 &> /dev/null; then
                if sqlite3 "$db_file" "PRAGMA integrity_check;" 2>&1 | grep -q "ok"; then
                    log_success "Database integrity check passed"
                    ((TESTS_PASSED++))
                else
                    log_error "Database integrity check failed"
                    ((TESTS_FAILED++))
                fi
            else
                log_warn "sqlite3 command not found, skipping integrity check"
            fi
        fi
    fi
}

# Print summary
print_summary() {
    echo ""
    echo "========================================"
    echo "  Test Summary"
    echo "========================================"
    echo ""
    echo -e "Passed: ${GREEN}$TESTS_PASSED${NC}"
    echo -e "Failed: ${RED}$TESTS_FAILED${NC}"
    echo ""

    if [ $TESTS_FAILED -eq 0 ]; then
        echo -e "${GREEN}All tests passed!${NC}"
        return 0
    else
        echo -e "${RED}Some tests failed.${NC}"
        return 1
    fi
}

# Main
main() {
    local target="${1:-all}"

    echo ""
    echo "========================================"
    echo "  Mixed Test Runner"
    echo "========================================"
    echo ""

    case "$target" in
        frontend)
            run_frontend_tests
            ;;
        backend)
            run_backend_tests
            ;;
        database)
            run_database_tests
            ;;
        all|*)
            [ "$HAS_FRONTEND" = true ] && run_frontend_tests
            [ "$HAS_BACKEND" = true ] && run_backend_tests
            [ "$HAS_DATABASE" = true ] && run_database_tests
            ;;
    esac

    print_summary
}

# Run main
main "$@"
