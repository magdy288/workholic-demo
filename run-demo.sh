#!/usr/bin/env bash
# =============================================================================
#  Workholic demo runner
#
#  One command to prepare the demo dataset and start Workholic with Docker.
#
#    ./run-demo.sh            prepare dataset, pull images, start everything
#    ./run-demo.sh --help     show all commands and options
#
#  What "up" does:
#    1. Checks that Docker and Docker Compose are installed and running
#    2. Puts jobs-market-normalized.parquet into ./demo-data/
#         - uses the copy already in the repository, or
#         - finds it elsewhere in the repository and copies it, or
#         - downloads it from DATASET_URL / --dataset-url
#    3. Validates the file (not empty, real Parquet, not a Git LFS pointer)
#    4. Pulls the Docker Hub images and starts the stack with
#       docker-compose.hub.yaml
#    5. Waits until the backend is healthy and prints the URLs
# =============================================================================

set -Eeuo pipefail

# --- Configuration -----------------------------------------------------------
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
COMPOSE_FILE="${COMPOSE_FILE:-docker-compose.hub.yaml}"
DATA_DIR="${DATA_DIR:-demo-data}"
DATASET_NAME="${DATASET_NAME:-jobs-market-normalized.parquet}"
DATASET_URL="${DATASET_URL:-}"          # optional: download source if no local copy
DATASET_SHA256="${DATASET_SHA256:-}"    # optional: verify the file's checksum
FRONTEND_PORT="${FRONTEND_PORT:-3000}"  # must match docker-compose.hub.yaml
BACKEND_PORT="${BACKEND_PORT:-8000}"    # must match docker-compose.hub.yaml
WAIT_SECONDS="${WAIT_SECONDS:-180}"

# Places where the dataset may already be inside the repository.
DATASET_SEARCH_PATHS=(
  "${DATA_DIR}/${DATASET_NAME}"
  "${DATASET_NAME}"
  "data/${DATASET_NAME}"
  "dataset/${DATASET_NAME}"
  "datasets/${DATASET_NAME}"
)

# --- Output helpers ----------------------------------------------------------
if [[ -t 1 ]]; then
  BOLD=$'\033[1m'; DIM=$'\033[2m'; RED=$'\033[31m'; GREEN=$'\033[32m'
  YELLOW=$'\033[33m'; BLUE=$'\033[34m'; RESET=$'\033[0m'
else
  BOLD=""; DIM=""; RED=""; GREEN=""; YELLOW=""; BLUE=""; RESET=""
fi

info()  { printf '%s==>%s %s\n' "${BLUE}${BOLD}" "${RESET}" "$*"; }
ok()    { printf '%s ✔ %s%s\n' "${GREEN}" "$*" "${RESET}"; }
warn()  { printf '%s ! %s%s\n' "${YELLOW}" "$*" "${RESET}" >&2; }
die()   { printf '%s ✖ %s%s\n' "${RED}" "$*" "${RESET}" >&2; exit 1; }

TMP_FILE=""
cleanup() { [[ -n "${TMP_FILE}" && -f "${TMP_FILE}" ]] && rm -f "${TMP_FILE}"; return 0; }
trap cleanup EXIT
trap 'die "Unexpected error on line ${LINENO}. Run with: bash -x ./run-demo.sh for details."' ERR

usage() {
  cat <<EOF
${BOLD}Workholic demo runner${RESET}

${BOLD}Usage${RESET}
  ./run-demo.sh [command] [options]

${BOLD}Commands${RESET}
  up         Prepare the dataset, pull images and start Workholic (default)
  down       Stop and remove the containers (keeps your data and accounts)
  restart    Restart the running services
  status     Show service status and health
  logs       Follow the logs of all services (Ctrl+C to leave)
  update     Pull the latest images and recreate the services
  data       Only prepare and validate the dataset, do not start Docker services
  reset      Stop everything and delete the saved accounts volume (asks first)

${BOLD}Options${RESET}
  --no-pull              Skip pulling images (use the ones already on this machine)
  --dataset-url URL      Download the dataset from URL if no local copy exists
  --sha256 HASH          Verify the dataset against this SHA-256 checksum
  -h, --help             Show this help

${BOLD}Environment variables${RESET}
  DATASET_URL, DATASET_SHA256, COMPOSE_FILE, DATA_DIR, DATASET_NAME,
  FRONTEND_PORT, BACKEND_PORT, WAIT_SECONDS

${BOLD}Examples${RESET}
  ./run-demo.sh
  ./run-demo.sh --dataset-url https://example.com/${DATASET_NAME}
  ./run-demo.sh logs
EOF
}

# --- Docker helpers ----------------------------------------------------------
COMPOSE=()

detect_docker() {
  command -v docker >/dev/null 2>&1 \
    || die "Docker is not installed. Install Docker Desktop (Windows/macOS) or Docker Engine (Linux): https://docs.docker.com/get-docker/"

  docker info >/dev/null 2>&1 \
    || die "Docker is installed but not running (or you lack permission). Start Docker Desktop / the Docker service and try again."

  if docker compose version >/dev/null 2>&1; then
    COMPOSE=(docker compose -f "${COMPOSE_FILE}")
  elif command -v docker-compose >/dev/null 2>&1; then
    COMPOSE=(docker-compose -f "${COMPOSE_FILE}")
  else
    die "Docker Compose was not found. Install the Compose plugin: https://docs.docker.com/compose/install/"
  fi
  ok "Docker is ready"
}

require_compose_file() {
  [[ -f "${COMPOSE_FILE}" ]] || die "Compose file '${COMPOSE_FILE}' not found in ${SCRIPT_DIR}."
}

# --- Dataset helpers ---------------------------------------------------------
file_size() { wc -c < "$1" | tr -d '[:space:]'; }

sha256_of() {
  if command -v sha256sum >/dev/null 2>&1; then sha256sum "$1" | awk '{print $1}'
  elif command -v shasum  >/dev/null 2>&1; then shasum -a 256 "$1" | awk '{print $1}'
  else return 1
  fi
}

human_size() {
  local bytes="$1"
  awk -v b="${bytes}" 'BEGIN {
    split("B KB MB GB", u, " "); i = 1
    while (b >= 1024 && i < 4) { b /= 1024; i++ }
    printf "%.1f %s", b, u[i]
  }'
}

validate_dataset() {
  local path="$1" size magic
  [[ -f "${path}" ]] || return 1

  size="$(file_size "${path}")"
  if [[ "${size}" -lt 1024 ]]; then
    if head -c 64 "${path}" 2>/dev/null | grep -q "git-lfs"; then
      die "${path} is a Git LFS pointer, not the real dataset. Run: git lfs install && git lfs pull"
    fi
    die "${path} is only ${size} bytes - it looks empty or corrupted. Re-download the dataset."
  fi

  magic="$(head -c 4 "${path}" 2>/dev/null || true)"
  [[ "${magic}" == "PAR1" ]] \
    || die "${path} is not a valid Parquet file (missing PAR1 header). It may be an HTML error page or a partial download."

  if [[ -n "${DATASET_SHA256}" ]]; then
    local actual
    actual="$(sha256_of "${path}")" || die "Cannot verify checksum: no sha256sum/shasum available."
    [[ "${actual}" == "${DATASET_SHA256}" ]] \
      || die "Checksum mismatch for ${path}. Expected ${DATASET_SHA256}, got ${actual}."
    ok "Checksum verified"
  fi
  return 0
}

download_dataset() {
  local url="$1" target="$2" tmp
  tmp="$(mktemp "${target}.XXXXXX.part")"
  TMP_FILE="${tmp}"

  info "Downloading dataset from ${url}"
  if command -v curl >/dev/null 2>&1; then
    curl -fL --retry 3 --retry-delay 2 --progress-bar -o "${tmp}" "${url}" \
      || die "Download failed. Check the URL and your internet connection."
  elif command -v wget >/dev/null 2>&1; then
    wget -q --show-progress --tries=3 -O "${tmp}" "${url}" \
      || die "Download failed. Check the URL and your internet connection."
  else
    die "Neither curl nor wget is installed, so the dataset cannot be downloaded."
  fi

  validate_dataset "${tmp}"
  mv -f "${tmp}" "${target}"
  TMP_FILE=""
}

prepare_dataset() {
  local target="${DATA_DIR}/${DATASET_NAME}" found="" candidate
  mkdir -p "${DATA_DIR}"
  info "Preparing dataset (${target})"

  for candidate in "${DATASET_SEARCH_PATHS[@]}"; do
    if [[ -f "${candidate}" ]]; then found="${candidate}"; break; fi
  done

  if [[ -n "${found}" ]]; then
    validate_dataset "${found}"
    if [[ "${found}" != "${target}" ]]; then
      cp -f "${found}" "${target}"
      ok "Copied ${found} -> ${target}"
    else
      ok "Found dataset in repository"
    fi
  elif [[ -n "${DATASET_URL}" ]]; then
    download_dataset "${DATASET_URL}" "${target}"
    ok "Dataset downloaded"
  else
    die "Dataset not found. Place ${DATASET_NAME} in ${DATA_DIR}/ or run: ./run-demo.sh --dataset-url <URL>"
  fi

  # The backend runs as a non-root user inside the container, so the file must be world-readable.
  chmod 755 "${DATA_DIR}"
  chmod 644 "${target}"

  ok "Dataset ready: ${target} ($(human_size "$(file_size "${target}")"))"
}

# --- Runtime helpers ---------------------------------------------------------
port_in_use() {
  (exec 3<>"/dev/tcp/127.0.0.1/$1") 2>/dev/null && return 0 || return 1
}

check_ports() {
  # Only meaningful when our own stack is not already running.
  if [[ -n "$("${COMPOSE[@]}" ps -q 2>/dev/null || true)" ]]; then return 0; fi
  local port
  for port in "${FRONTEND_PORT}" "${BACKEND_PORT}"; do
    if port_in_use "${port}"; then
      die "Port ${port} is already in use on this machine. Stop the other program, or change the port mapping in ${COMPOSE_FILE}."
    fi
  done
}

wait_for_backend() {
  local cid status waited=0
  cid="$("${COMPOSE[@]}" ps -q backend 2>/dev/null || true)"
  [[ -n "${cid}" ]] || die "Backend container was not created. Run: ./run-demo.sh logs"

  info "Waiting for the backend to become healthy (up to ${WAIT_SECONDS}s)"
  while (( waited < WAIT_SECONDS )); do
    status="$(docker inspect -f '{{if .State.Health}}{{.State.Health.Status}}{{else}}{{.State.Status}}{{end}}' "${cid}" 2>/dev/null || echo unknown)"
    case "${status}" in
      healthy|running) ok "Backend is ${status}"; return 0 ;;
      unhealthy|exited|dead)
        "${COMPOSE[@]}" logs --tail 40 backend || true
        die "Backend is ${status}. Check that ${DATA_DIR}/${DATASET_NAME} is valid (see logs above)." ;;
    esac
    sleep 3; waited=$((waited + 3))
  done
  die "Backend did not become healthy within ${WAIT_SECONDS}s. Run: ./run-demo.sh logs"
}

wait_for_frontend() {
  command -v curl >/dev/null 2>&1 || return 0
  local waited=0
  info "Waiting for the dashboard to respond"
  while (( waited < 60 )); do
    if curl -fs -o /dev/null --max-time 3 "http://127.0.0.1:${FRONTEND_PORT}"; then
      ok "Dashboard is responding"; return 0
    fi
    sleep 2; waited=$((waited + 2))
  done
  warn "Dashboard has not answered yet. It may still be starting - check: ./run-demo.sh logs"
}

print_summary() {
  cat <<EOF

${GREEN}${BOLD}Workholic is running.${RESET}

  Dashboard   ${BOLD}http://localhost:${FRONTEND_PORT}${RESET}   (create an account on first visit)
  API health  http://localhost:${BACKEND_PORT}/health

  ${DIM}Logs:   ./run-demo.sh logs
  Status: ./run-demo.sh status
  Stop:   ./run-demo.sh down${RESET}

EOF
}

# --- Commands ----------------------------------------------------------------
cmd_up() {
  local pull=1
  [[ "${NO_PULL:-0}" == "1" ]] && pull=0

  detect_docker
  require_compose_file
  prepare_dataset
  check_ports

  if (( pull )); then
    info "Pulling images from Docker Hub"
    "${COMPOSE[@]}" pull
  fi

  info "Starting Workholic"
  "${COMPOSE[@]}" up -d

  wait_for_backend
  wait_for_frontend
  print_summary
}

cmd_down()    { detect_docker; require_compose_file; info "Stopping Workholic"; "${COMPOSE[@]}" down; ok "Stopped"; }
cmd_restart() { detect_docker; require_compose_file; info "Restarting"; "${COMPOSE[@]}" restart; wait_for_backend; ok "Restarted"; }
cmd_status()  { detect_docker; require_compose_file; "${COMPOSE[@]}" ps; }
cmd_logs()    { detect_docker; require_compose_file; "${COMPOSE[@]}" logs -f --tail 100; }
cmd_data()    { prepare_dataset; }

cmd_update() {
  detect_docker; require_compose_file; prepare_dataset
  info "Pulling the latest images"
  "${COMPOSE[@]}" pull
  info "Recreating services"
  "${COMPOSE[@]}" up -d
  wait_for_backend; wait_for_frontend; print_summary
}

cmd_reset() {
  detect_docker; require_compose_file
  warn "This stops Workholic and DELETES the saved user accounts and API keys (Docker volume)."
  read -r -p "Type 'yes' to continue: " answer
  [[ "${answer}" == "yes" ]] || { info "Cancelled"; return 0; }
  "${COMPOSE[@]}" down --volumes
  ok "Stopped and removed the accounts volume"
}

# --- Argument parsing --------------------------------------------------------
main() {
  cd "${SCRIPT_DIR}"

  local command="up"
  if [[ $# -gt 0 && "$1" != -* ]]; then command="$1"; shift; fi

  while [[ $# -gt 0 ]]; do
    case "$1" in
      --no-pull)      NO_PULL=1 ;;
      --dataset-url)  [[ $# -ge 2 ]] || die "--dataset-url needs a value"; DATASET_URL="$2"; shift ;;
      --sha256)       [[ $# -ge 2 ]] || die "--sha256 needs a value"; DATASET_SHA256="$2"; shift ;;
      -h|--help)      usage; exit 0 ;;
      *)              die "Unknown option: $1 (try --help)" ;;
    esac
    shift
  done

  case "${command}" in
    up)       cmd_up ;;
    down)     cmd_down ;;
    restart)  cmd_restart ;;
    status)   cmd_status ;;
    logs)     cmd_logs ;;
    update)   cmd_update ;;
    data)     cmd_data ;;
    reset)    cmd_reset ;;
    help)     usage ;;
    *)        die "Unknown command: ${command} (try --help)" ;;
  esac
}

main "$@"
