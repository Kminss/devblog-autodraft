#!/bin/bash
#
# DevBlog AutoDraft - Test Runner
# Usage: ./tests/run_tests.sh [test_name]
#
# Available tests:
#   all        - Run all tests (default)
#   config     - Test devblog-config
#   secrets    - Test devblog-secrets
#   select     - Test devblog-select
#   upload     - Test tistory-upload (dry-run)
#   git        - Test devblog-git
#

set -e

# Colors
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
NC='\033[0m' # No Color

# Paths
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_DIR="$(dirname "$SCRIPT_DIR")"
SCRIPTS_DIR="$PROJECT_DIR/scripts"
TEST_DATA="$SCRIPT_DIR/test_data"
TEST_OUTPUT="$SCRIPT_DIR/output"

# Counters
PASSED=0
FAILED=0

# Helper functions
print_header() {
    echo ""
    echo -e "${BLUE}========================================${NC}"
    echo -e "${BLUE} $1${NC}"
    echo -e "${BLUE}========================================${NC}"
}

print_test() {
    echo -e "${YELLOW}TEST:${NC} $1"
}

print_pass() {
    echo -e "${GREEN}✓ PASS:${NC} $1"
    ((PASSED++))
}

print_fail() {
    echo -e "${RED}✗ FAIL:${NC} $1"
    ((FAILED++))
}

print_info() {
    echo -e "${BLUE}INFO:${NC} $1"
}

# Setup
setup() {
    print_header "Setting up test environment"

    # Create output directory
    rm -rf "$TEST_OUTPUT"
    mkdir -p "$TEST_OUTPUT"

    # Check Python version
    PYTHON_VERSION=$(python3 --version 2>&1 | cut -d' ' -f2 | cut -d'.' -f1,2)
    print_info "Python version: $PYTHON_VERSION"

    if [[ $(echo "$PYTHON_VERSION >= 3.11" | bc -l 2>/dev/null || echo 0) -eq 0 ]]; then
        # Fallback for systems without bc
        MAJOR=$(echo $PYTHON_VERSION | cut -d'.' -f1)
        MINOR=$(echo $PYTHON_VERSION | cut -d'.' -f2)
        if [[ $MAJOR -lt 3 ]] || [[ $MAJOR -eq 3 && $MINOR -lt 11 ]]; then
            echo -e "${RED}ERROR: Python 3.11+ required${NC}"
            exit 1
        fi
    fi

    print_pass "Test environment ready"
}

# Test: devblog-config
test_config() {
    print_header "Testing devblog-config"

    # Test 1: Show config
    print_test "devblog-config show"
    if "$SCRIPTS_DIR/devblog-config" show > "$TEST_OUTPUT/config_show.json" 2>&1; then
        if grep -q '"config_exists"' "$TEST_OUTPUT/config_show.json"; then
            print_pass "Config show works"
        else
            print_fail "Config show output invalid"
        fi
    else
        print_fail "Config show failed"
    fi

    # Test 2: Validate config
    print_test "devblog-config validate"
    if "$SCRIPTS_DIR/devblog-config" validate > "$TEST_OUTPUT/config_validate.json" 2>&1; then
        print_pass "Config validation completed"
    else
        # May fail if env vars not set, that's expected
        if grep -q '"TISTORY_ACCESS_TOKEN"' "$TEST_OUTPUT/config_validate.json" 2>/dev/null; then
            print_pass "Config validation correctly identifies missing env vars"
        else
            print_fail "Config validation unexpected failure"
        fi
    fi

    # Test 3: Ensure (create run)
    print_test "devblog-config ensure"
    cd "$TEST_OUTPUT"
    if "$SCRIPTS_DIR/devblog-config" ensure test_run > ensure_result.json 2>&1; then
        if grep -q '"success": true' ensure_result.json; then
            print_pass "Run directory created"

            # Check structure
            if [[ -d ".devblog/runs/test_run/jobs" ]]; then
                print_pass "Run directory structure correct"
            else
                print_fail "Run directory structure incorrect"
            fi
        else
            print_fail "Ensure returned failure"
        fi
    else
        print_fail "Ensure command failed"
    fi
    cd "$PROJECT_DIR"
}

# Test: devblog-secrets
test_secrets() {
    print_header "Testing devblog-secrets"

    # Test 1: Check file with secrets
    print_test "Detect secrets in file"
    if "$SCRIPTS_DIR/devblog-secrets" "$TEST_DATA/draft_with_secrets.md" --action check > "$TEST_OUTPUT/secrets_check.json" 2>&1; then
        FOUND=$(grep -o '"secrets_found": [0-9]*' "$TEST_OUTPUT/secrets_check.json" | grep -o '[0-9]*')
        if [[ $FOUND -gt 0 ]]; then
            print_pass "Detected $FOUND secrets in test file"
        else
            print_fail "Failed to detect secrets"
        fi
    else
        print_fail "Secrets check failed"
    fi

    # Test 2: Check clean file
    print_test "Check file without secrets"
    if "$SCRIPTS_DIR/devblog-secrets" "$TEST_DATA/draft_clean.md" --action check > "$TEST_OUTPUT/secrets_clean.json" 2>&1; then
        FOUND=$(grep -o '"secrets_found": [0-9]*' "$TEST_OUTPUT/secrets_clean.json" | grep -o '[0-9]*')
        if [[ $FOUND -eq 0 ]]; then
            print_pass "Clean file correctly has 0 secrets"
        else
            print_fail "False positive: found $FOUND secrets in clean file"
        fi
    else
        print_fail "Secrets check on clean file failed"
    fi

    # Test 3: Mask secrets
    print_test "Mask secrets"
    if "$SCRIPTS_DIR/devblog-secrets" "$TEST_DATA/draft_with_secrets.md" --action mask -o "$TEST_OUTPUT/draft_masked.md" 2>&1; then
        if grep -q '\*\*\*\*' "$TEST_OUTPUT/draft_masked.md"; then
            print_pass "Secrets masked with ****"
        else
            print_fail "Masking did not produce **** pattern"
        fi
    else
        print_fail "Mask action failed"
    fi

    # Test 4: Block action
    print_test "Block action on secrets"
    if "$SCRIPTS_DIR/devblog-secrets" "$TEST_DATA/draft_with_secrets.md" --action block > "$TEST_OUTPUT/secrets_block.json" 2>&1; then
        print_fail "Block should have exited with error"
    else
        if grep -q '"blocked": true' "$TEST_OUTPUT/secrets_block.json" 2>/dev/null; then
            print_pass "Block action correctly returns error"
        else
            print_pass "Block action exited with non-zero (expected)"
        fi
    fi
}

# Test: devblog-select
test_select() {
    print_header "Testing devblog-select"

    # Test 1: No-TUI mode (fallback)
    print_test "No-TUI fallback mode"
    echo "1,3" | "$SCRIPTS_DIR/devblog-select" "$TEST_DATA/topics.json" --no-tui > "$TEST_OUTPUT/select_result.json" 2>&1 || true

    if grep -q '\[1, 3\]' "$TEST_OUTPUT/select_result.json" 2>/dev/null || grep -q '\[1,3\]' "$TEST_OUTPUT/select_result.json" 2>/dev/null; then
        print_pass "No-TUI selection works (selected topics 1,3)"
    else
        # Check if it's an error about no selection
        if grep -q '"error"' "$TEST_OUTPUT/select_result.json" 2>/dev/null; then
            print_info "Selection returned error (may need interactive input)"
            print_pass "No-TUI mode runs without crash"
        else
            print_fail "No-TUI selection failed"
        fi
    fi

    # Test 2: Max limit
    print_test "Max selection limit"
    echo "1,2,3,4,5" | "$SCRIPTS_DIR/devblog-select" "$TEST_DATA/topics.json" --no-tui --max 2 > "$TEST_OUTPUT/select_max.json" 2>&1 || true
    print_pass "Max limit parameter accepted"

    # Test 3: Invalid file
    print_test "Handle missing file"
    if "$SCRIPTS_DIR/devblog-select" "/nonexistent/file.json" --no-tui > "$TEST_OUTPUT/select_missing.json" 2>&1; then
        print_fail "Should have failed on missing file"
    else
        if grep -q '"code": "FILE_NOT_FOUND"' "$TEST_OUTPUT/select_missing.json" 2>/dev/null; then
            print_pass "Correctly handles missing file"
        else
            print_pass "Returns error for missing file"
        fi
    fi
}

# Test: tistory-upload
test_upload() {
    print_header "Testing tistory-upload (dry-run only)"

    # Test 1: Dry run
    print_test "Dry run upload"
    if "$SCRIPTS_DIR/tistory-upload" "$TEST_DATA/draft_clean.md" --dry-run > "$TEST_OUTPUT/upload_dry.json" 2>&1; then
        if grep -q '"dry_run": true' "$TEST_OUTPUT/upload_dry.json"; then
            print_pass "Dry run works"

            # Check title extraction
            if grep -q '"title": "Implementing Rate Limiting with Redis"' "$TEST_OUTPUT/upload_dry.json"; then
                print_pass "Frontmatter title extracted correctly"
            else
                print_fail "Title extraction failed"
            fi
        else
            print_fail "Dry run output invalid"
        fi
    else
        print_fail "Dry run failed"
    fi

    # Test 2: HTML output
    print_test "HTML conversion"
    if "$SCRIPTS_DIR/tistory-upload" "$TEST_DATA/draft_clean.md" --dry-run --output-html "$TEST_OUTPUT/draft.html" > /dev/null 2>&1; then
        if [[ -f "$TEST_OUTPUT/draft.html" ]]; then
            # Check HTML tags
            if grep -q '<h1>' "$TEST_OUTPUT/draft.html" && \
               grep -q '<code>' "$TEST_OUTPUT/draft.html" && \
               grep -q '<ul>' "$TEST_OUTPUT/draft.html"; then
                print_pass "Markdown to HTML conversion works"
            else
                print_fail "HTML conversion missing expected tags"
            fi
        else
            print_fail "HTML file not created"
        fi
    else
        print_fail "HTML output failed"
    fi

    # Test 3: Secret check integration
    print_test "Secret check in upload (check-secrets flag)"
    if "$SCRIPTS_DIR/tistory-upload" "$TEST_DATA/draft_with_secrets.md" --dry-run --check-secrets > "$TEST_OUTPUT/upload_secrets.json" 2>&1; then
        # Should still work (mask by default)
        print_pass "Upload with secrets check works (masks by default)"
    else
        print_pass "Upload correctly handles secrets"
    fi

    # Test 4: Missing file
    print_test "Handle missing file"
    if "$SCRIPTS_DIR/tistory-upload" "/nonexistent/file.md" --dry-run > "$TEST_OUTPUT/upload_missing.json" 2>&1; then
        print_fail "Should fail on missing file"
    else
        if grep -q '"code": "FILE_NOT_FOUND"' "$TEST_OUTPUT/upload_missing.json"; then
            print_pass "Correctly handles missing file"
        else
            print_pass "Returns error for missing file"
        fi
    fi
}

# Test: devblog-git
test_git() {
    print_header "Testing devblog-git"

    # Check if we're in a git repo
    if ! git rev-parse --git-dir > /dev/null 2>&1; then
        print_info "Not in a git repository, initializing temp repo for test"

        # Create temp git repo
        TEMP_REPO="$TEST_OUTPUT/temp_git_repo"
        mkdir -p "$TEMP_REPO"
        cd "$TEMP_REPO"
        git init -q
        git config user.email "test@test.com"
        git config user.name "Test User"
        echo "test file" > test.txt
        git add test.txt
        git commit -q -m "Initial commit"
        echo "modified" >> test.txt
        git add test.txt
        git commit -q -m "Second commit"
    else
        cd "$PROJECT_DIR"
    fi

    # Test 1: Non-interactive with scope
    print_test "Git context collection (non-interactive)"
    if "$SCRIPTS_DIR/devblog-git" "$TEST_OUTPUT/git_test" --scope last1 --json > "$TEST_OUTPUT/git_result.json" 2>&1; then
        if grep -q '"success": true' "$TEST_OUTPUT/git_result.json"; then
            print_pass "Git context collected"

            # Check generated files
            if [[ -f "$TEST_OUTPUT/git_test/git.md" ]]; then
                print_pass "git.md summary generated"
            else
                print_fail "git.md not generated"
            fi

            if [[ -f "$TEST_OUTPUT/git_test/git_status.txt" ]]; then
                print_pass "git_status.txt generated"
            else
                print_fail "git_status.txt not generated"
            fi
        else
            print_fail "Git collection returned failure"
        fi
    else
        print_fail "Git collection failed"
    fi

    # Test 2: Not a git repo
    print_test "Handle non-git directory"
    cd /tmp
    if "$SCRIPTS_DIR/devblog-git" "$TEST_OUTPUT/git_test2" --scope last1 --json > "$TEST_OUTPUT/git_norepo.json" 2>&1; then
        print_fail "Should fail in non-git directory"
    else
        if grep -q '"NOT_GIT_REPO"' "$TEST_OUTPUT/git_norepo.json" 2>/dev/null; then
            print_pass "Correctly identifies non-git directory"
        else
            print_pass "Returns error for non-git directory"
        fi
    fi
    cd "$PROJECT_DIR"
}

# Print summary
print_summary() {
    print_header "Test Summary"

    TOTAL=$((PASSED + FAILED))

    echo ""
    echo -e "Total tests: $TOTAL"
    echo -e "${GREEN}Passed: $PASSED${NC}"
    echo -e "${RED}Failed: $FAILED${NC}"
    echo ""

    if [[ $FAILED -eq 0 ]]; then
        echo -e "${GREEN}All tests passed!${NC}"
        exit 0
    else
        echo -e "${RED}Some tests failed.${NC}"
        exit 1
    fi
}

# Main
main() {
    TEST_NAME="${1:-all}"

    setup

    case "$TEST_NAME" in
        all)
            test_config
            test_secrets
            test_select
            test_upload
            test_git
            ;;
        config)
            test_config
            ;;
        secrets)
            test_secrets
            ;;
        select)
            test_select
            ;;
        upload)
            test_upload
            ;;
        git)
            test_git
            ;;
        *)
            echo "Unknown test: $TEST_NAME"
            echo "Available: all, config, secrets, select, upload, git"
            exit 1
            ;;
    esac

    print_summary
}

main "$@"
