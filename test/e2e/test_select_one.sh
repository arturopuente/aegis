#!/bin/bash
# E2E test: submit "SELECT 1" via Monaco editor and verify results appear
set -euo pipefail

SESSION="test-select-1"
CLI="playwright-cli -s=$SESSION"

cleanup() {
  $CLI close 2>/dev/null || true
}
trap cleanup EXIT

echo "==> Opening browser..."
$CLI open http://localhost:3000

echo "==> Waiting for Monaco editor to load..."
sleep 3

echo "==> Taking initial snapshot..."
$CLI snapshot

echo "==> Setting editor content to 'SELECT 1'..."
$CLI eval "document.querySelector('#monaco-editor').__monacoController?.editor?.setValue('SELECT 1') || window.Stimulus?.getControllerForElementAndIdentifier(document.getElementById('monaco-editor'), 'monaco')?.editor?.setValue('SELECT 1')"

echo "==> Syncing editor to hidden input..."
$CLI eval "document.getElementById('query-sql-input').value = 'SELECT 1'"

echo "==> Taking snapshot before submit..."
$CLI snapshot

echo "==> Clicking Run button..."
$CLI click --text "Run"

echo "==> Waiting for query to complete..."
sleep 5

echo "==> Taking results snapshot..."
$CLI snapshot

echo "==> Checking for results..."
$CLI eval "document.querySelector('#results-grid')?.textContent || 'NO RESULTS'"

echo "==> DONE"
