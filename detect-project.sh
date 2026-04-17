#!/bin/bash

# =============================================================================
# detect-project.sh - Project Type Detection
# =============================================================================
# Detects the technology stack used in the project:
# - Frontend: Vue/Vite, Next.js, React, etc.
# - Backend: Python/FastAPI, Node.js, Go, etc.
# - Database: SQLite, PostgreSQL, MongoDB, etc.
# =============================================================================

set -e

# Colors for output
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
NC='\033[0m' # No Color

# Project root directory (parent of auto-dev-agent)
PROJECT_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"

# Default values
FRONTEND_TYPE="none"
BACKEND_TYPE="none"
DATABASE_TYPE="none"
HAS_FRONTEND=false
HAS_BACKEND=false
HAS_DATABASE=false

# Detect frontend type
detect_frontend() {
    local frontend_dir="$PROJECT_ROOT"

    # Check for Vue/Vite
    if [ -f "$frontend_dir/package.json" ]; then
        if grep -q '"vite"' "$frontend_dir/package.json" 2>/dev/null; then
            if grep -q '"vue"' "$frontend_dir/package.json" 2>/dev/null || [ -f "$frontend_dir/vite.config.js" ] || [ -f "$frontend_dir/vue.config.js" ]; then
                FRONTEND_TYPE="vue-vite"
                return
            fi
        fi

        # Check for Next.js
        if grep -q '"next"' "$frontend_dir/package.json" 2>/dev/null || [ -f "$frontend_dir/next.config.js" ]; then
            FRONTEND_TYPE="nextjs"
            return
        fi

        # Check for React (CRA or Vite)
        if grep -q '"react"' "$frontend_dir/package.json" 2>/dev/null; then
            FRONTEND_TYPE="react"
            return
        fi
    fi

    # Check for Nuxt
    if [ -f "$frontend_dir/nuxt.config.ts" ] || [ -f "$frontend_dir/nuxt.config.js" ]; then
        FRONTEND_TYPE="nuxt"
        return
    fi

    # Check Svelte
    if [ -f "$frontend_dir/vite.config.js" ] && [ -f "$frontend_dir/package.json" ]; then
        if grep -q '"svelte"' "$frontend_dir/package.json" 2>/dev/null; then
            FRONTEND_TYPE="svelte"
            return
        fi
    fi
}

# Detect backend type
detect_backend() {
    local backend_dir="$PROJECT_ROOT/backend"
    local root_dir="$PROJECT_ROOT"

    # Check backend subdirectory first
    if [ -d "$backend_dir" ]; then
        root_dir="$backend_dir"
    fi

    # Python/FastAPI or Django
    if [ -f "$root_dir/requirements.txt" ]; then
        if grep -qi "fastapi" "$root_dir/requirements.txt" 2>/dev/null; then
            BACKEND_TYPE="python-fastapi"
            return
        fi
        if grep -qi "django" "$root_dir/requirements.txt" 2>/dev/null; then
            BACKEND_TYPE="python-django"
            return
        fi
        if grep -qi "flask" "$root_dir/requirements.txt" 2>/dev/null; then
            BACKEND_TYPE="python-flask"
            return
        fi
        BACKEND_TYPE="python"
        return
    fi

    # Go
    if [ -f "$root_dir/go.mod" ]; then
        BACKEND_TYPE="go"
        return
    fi

    # Node.js/Express
    if [ -f "$root_dir/package.json" ]; then
        if grep -q '"express"' "$root_dir/package.json" 2>/dev/null; then
            BACKEND_TYPE="node-express"
            return
        fi
        BACKEND_TYPE="node"
        return
    fi

    # Java Spring Boot
    if [ -f "$root_dir/pom.xml" ] || [ -f "$root_dir/build.gradle" ]; then
        BACKEND_TYPE="java-spring"
        return
    fi
}

# Detect database type
detect_database() {
    local backend_dir="$PROJECT_ROOT/backend"
    local root_dir="$PROJECT_ROOT"

    # Check backend subdirectory first
    if [ -d "$backend_dir" ]; then
        root_dir="$backend_dir"
    fi

    # SQLite
    if [ -f "$root_dir/"*.db ] || [ -f "$root_dir/data/"*.db ] || [ -f "$root_dir/"*.sqlite3 ]; then
        DATABASE_TYPE="sqlite"
        return
    fi

    # Check configuration files
    if [ -f "$root_dir/.env" ] || [ -f "$root_dir/.env.local" ]; then
        if grep -qi "DATABASE_URL" "$root_dir/.env"* 2>/dev/null; then
            local db_url=$(grep -i "DATABASE_URL" "$root_dir/.env"* 2>/dev/null | head -1)
            if echo "$db_url" | grep -qi "postgresql\|postgres"; then
                DATABASE_TYPE="postgresql"
                return
            fi
            if echo "$db_url" | grep -qi "mysql"; then
                DATABASE_TYPE="mysql"
                return
            fi
            if echo "$db_url" | grep -qi "mongodb\|mongo"; then
                DATABASE_TYPE="mongodb"
                return
            fi
        fi
    fi

    # Check for database config files
    if [ -f "$root_dir/config.py" ] || [ -f "$root_dir/settings.py" ]; then
        if grep -qi "sqlite" "$root_dir/config.py" "$root_dir/settings.py" 2>/dev/null; then
            DATABASE_TYPE="sqlite"
            return
        fi
        if grep -qi "postgresql" "$root_dir/config.py" "$root_dir/settings.py" 2>/dev/null; then
            DATABASE_TYPE="postgresql"
            return
        fi
    fi

    # Check for Docker compose
    if [ -f "$root_dir/docker-compose.yml" ] || [ -f "$root_dir/docker-compose.yaml" ]; then
        if grep -qi "postgres\|postgresql" "$root_dir/docker-compose"* 2>/dev/null; then
            DATABASE_TYPE="postgresql"
            return
        fi
        if grep -qi "mongo" "$root_dir/docker-compose"* 2>/dev/null; then
            DATABASE_TYPE="mongodb"
            return
        fi
        if grep -qi "mysql" "$root_dir/docker-compose"* 2>/dev/null; then
            DATABASE_TYPE="mysql"
            return
        fi
    fi
}

# Run detection
detect_frontend
detect_backend
detect_database

# Set flags
[ "$FRONTEND_TYPE" != "none" ] && HAS_FRONTEND=true
[ "$BACKEND_TYPE" != "none" ] && HAS_BACKEND=true
[ "$DATABASE_TYPE" != "none" ] && HAS_DATABASE=true

# Output functions
get_frontend() { echo "$FRONTEND_TYPE"; }
get_backend() { echo "$BACKEND_TYPE"; }
get_database() { echo "$DATABASE_TYPE"; }

# Print detection results
print_detection() {
    echo ""
    echo "========================================"
    echo "  Project Type Detection Results"
    echo "========================================"
    echo ""

    if [ "$HAS_FRONTEND" = true ]; then
        echo -e "${GREEN}✓ Frontend${NC}: $FRONTEND_TYPE"
    else
        echo -e "${YELLOW}○ Frontend${NC}: Not detected"
    fi

    if [ "$HAS_BACKEND" = true ]; then
        echo -e "${GREEN}✓ Backend${NC}: $BACKEND_TYPE"
    else
        echo -e "${YELLOW}○ Backend${NC}: Not detected"
    fi

    if [ "$HAS_DATABASE" = true ]; then
        echo -e "${GREEN}✓ Database${NC}: $DATABASE_TYPE"
    else
        echo -e "${YELLOW}○ Database${NC}: Not detected"
    fi

    echo ""
}

# Export for use in other scripts
export FRONTEND_TYPE
export BACKEND_TYPE
export DATABASE_TYPE
export HAS_FRONTEND
export HAS_BACKEND
export HAS_DATABASE

# Main
if [ "$1" = "--json" ]; then
    # JSON output
    cat << EOF
{
  "frontend": "$FRONTEND_TYPE",
  "backend": "$BACKEND_TYPE",
  "database": "$DATABASE_TYPE",
  "has_frontend": $HAS_FRONTEND,
  "has_backend": $HAS_BACKEND,
  "has_database": $HAS_DATABASE
}
EOF
elif [ "$1" = "--frontend" ]; then
    echo "$FRONTEND_TYPE"
elif [ "$1" = "--backend" ]; then
    echo "$BACKEND_TYPE"
elif [ "$1" = "--database" ]; then
    echo "$DATABASE_TYPE"
else
    print_detection
fi
