
#!/usr/bin/env bash

failures=0

# Print a successful check
pass() {
    echo "PASS: $1"
}

# Print a failed check
fail() {
    echo "FAIL: $1"
    ((failures++))
}

# 1. Check project structure
check_structure() {
    echo "Checking project structure..."

    [[ -d batches ]] && pass "batches directory exists" || fail "batches directory missing"

    [[ -d scripts ]] && pass "scripts directory exists" || fail "scripts directory missing"

    [[ -d tests/sample_batches ]] && pass "sample_batches directory exists" || fail "sample_batches directory missing"

    [[ -f tests/expected_output.txt ]] && pass "expected_output.txt exists" || fail "expected_output.txt missing"
}

# 2. Check scripts
check_scripts() {
    echo "Checking shell scripts..."

    local found=0

    for file in scripts/*.sh; do
        [[ -f "$file" ]] || continue
        found=1

        local first_line
        first_line=$(head -n 1 "$file")

        if [[ "$first_line" != "#!/usr/bin/env bash" && "$first_line" != "#!/bin/bash" ]]; then
            fail "$file has an invalid shebang"
        elif [[ ! -x "$file" ]]; then
            fail "$file is not executable"
        elif bash -n "$file"; then
            pass "$file syntax is valid and executable"
        else
            fail "$file has a syntax error"
        fi
    done

    [[ "$found" -eq 1 ]] || fail "No shell scripts found"
}

# 3. Check for secrets
check_secrets() {
    echo "Checking for secrets..."

    if grep -rnE --exclude="check_ledger.sh" \
        'CARD_NUMBER=|CVV=|SECRET_KEY=' batches/ scripts/; then
        fail "Possible secret detected"
    else
        pass "No known secret patterns detected"
    fi
}

# 4. Validate batch CSV files
check_batches() {
    echo "Checking CSV batches..."

    local csv_files=(batches/*.csv)

    if [[ ! -f "${csv_files[0]}" ]]; then
        fail "No CSV files found in batches"
        return
    fi

    for file in "${csv_files[@]}"; do

        if [[ ! -s "$file" ]]; then
            fail "$file is empty"
            continue
        fi

        local line_number=0

        while IFS=, read -r tx_id category status amount extra; do
            ((line_number++))

            [[ -z "$tx_id$category$status$amount$extra" ]] && continue

            if [[ -z "$tx_id" || -z "$category" || -n "$extra" ]]; then
                fail "$file line $line_number has an invalid number of columns"
                continue
            fi

            if [[ ! "$status" =~ ^(APPROVED|DECLINED|FLAGGED)$ ]]; then
                fail "$file line $line_number has an invalid status"
                continue
            fi

            if [[ ! "$amount" =~ ^[0-9]+$ ]] || (( amount <= 0 )); then
                fail "$file line $line_number has an invalid amount"
                continue
            fi

        done < "$file"

    done

    pass "CSV validation completed"
}

# 5. Compare generated report with expected output
check_functional_test() {
    echo "Checking functional test..."

    if diff -u <(./scripts/generate_ledger.sh tests/sample_batches) tests/expected_output.txt; then
        pass "Generated report matches expected output"
    else
        fail "Generated report does not match expected output"
    fi
}

# Run all checks
check_structure
check_scripts
check_secrets
check_batches
check_functional_test

# Final result
echo ""

if [[ "$failures" -eq 0 ]]; then
    echo "RESULT: ALL CHECKS PASSED"
    exit 0
else
    echo "RESULT: $failures CHECK(S) FAILED" >&2
    exit 1
fi
