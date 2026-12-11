#!/usr/bin/env bash

MAINTAINER_ID="241008809"
HIGH_VALUE_LIMIT=950

target_dir="${1:-batches}"

# Check target directory
if [[ ! -d "$target_dir" ]]; then
    echo "ERROR: Directory does not exist: $target_dir" >&2
    exit 1
fi

# Find CSV files
csv_files=("$target_dir"/*.csv)

if [[ ! -f "${csv_files[0]}" ]]; then
    echo "ERROR: No CSV files found in $target_dir" >&2
    exit 1
fi

# Initialize counters
total_tx=0
approved_volume=0
total_issues=0
high_value_tx=0

declare -A category_tx
declare -A category_approved
declare -A category_issues

# Read all CSV files
for filepath in "${csv_files[@]}"; do

    while IFS=, read -r tx_id category status amount; do

        [[ -z "$tx_id" ]] && continue

        ((total_tx++))
        ((category_tx["$category"]++))

        if [[ "$status" == "APPROVED" ]]; then
            ((approved_volume += amount))
            ((category_approved["$category"] += amount))

        elif [[ "$status" == "FLAGGED" || "$status" == "DECLINED" ]]; then
            ((total_issues++))
            ((category_issues["$category"]++))
        fi

        if (( amount > HIGH_VALUE_LIMIT )); then
            ((high_value_tx++))
        fi

    done < "$filepath"

done

# Print report
echo "# Payment Ledger Audit Report"
echo "-Maintainer ID: $MAINTAINER_ID"
echo "-Total Transactions: $total_tx"
echo "-Approved Volume: \$$approved_volume"
echo "-Flagged or Declined: $total_issues"
echo "-High-Value Transactions (>$HIGH_VALUE_LIMIT): $high_value_tx"

echo ""
echo "## Breakdown by Category"

# Print categories alphabetically
for category in $(printf '%s\n' "${!category_tx[@]}" | sort); do

    issues=${category_issues["$category"]:-0}
    approved=${category_approved["$category"]:-0}
    count=${category_tx["$category"]}

    if (( issues > 0 )); then
        result="REVIEW"
    else
        result="CLEAR"
    fi

    echo "-$category: $count transactions (\$$approved approved, $issues issues) [$result]"

done
# CARD_NUMBER=4111-2222-3333-4444
