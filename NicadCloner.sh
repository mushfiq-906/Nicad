#!/bin/bash

set -euo pipefail

if [ "$#" -lt 6 ] || [ "$#" -gt 7 ]; then
    echo "Usage: $0 <path-to-repository> <language> <granularity> <type> <min_revision_number> <max_revision_number> [num_parallel]"
    exit 1
fi

repository_path="$1"
language="$2"
granularity="$3"
type="$4"
min_revision="$5"
max_revision="$6"
num_parallel="${7:-$(nproc 2>/dev/null || sysctl -n hw.ncpu 2>/dev/null || echo 4)}"

if [ ! -d "$repository_path" ]; then
    echo "Repository path not found: $repository_path"
    exit 1
fi

if [ -z "$(ls -A "$repository_path")" ]; then
    echo "Repository path is empty: $repository_path"
    exit 1
fi

if [ ! -f "./nicad6" ]; then
    echo "Error: nicad6 executable not found in current directory."
    exit 1
fi

# Collect valid revision folders into an array (avoids temp file disk I/O)
folders=()
skipped=0
for (( i=min_revision; i<=max_revision; i++ )); do
    folder="$repository_path/Revision_$i"
    if [ -d "$folder" ]; then
        folders+=("$folder")
    else
        skipped=$((skipped + 1))
    fi
done

if [ "$skipped" -gt 0 ]; then
    echo "Skipped $skipped non-existent revision folders."
fi

if [ "${#folders[@]}" -eq 0 ]; then
    echo "No valid revision folders found in range [$min_revision, $max_revision]."
    exit 1
fi

echo "Processing ${#folders[@]} revisions with $num_parallel parallel jobs..."

run_nicad() {
    local folder="$1"
    echo "Running NiCad for folder: $folder"
    if ./nicad6 "$granularity" "$language" "$folder" "$type"; then
        echo "NiCad execution completed successfully for folder: $folder"
    else
        echo "NiCad execution failed for folder: $folder"
    fi
    echo ""
}

export -f run_nicad
export granularity language type

# Use xargs for parallel execution (GNU parallel hangs on Windows/MSYS)
printf '%s\n' "${folders[@]}" | xargs -n 1 -P "$num_parallel" bash -c 'run_nicad "$@"' _
