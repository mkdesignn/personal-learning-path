#!/bin/sh
# Builds the app in Docker and serves it on http://localhost:4000.
#
#   ./run.sh                          run without Gemini (plans come from the skill graph)
#   GEMINI_API_KEY=your-key ./run.sh  run with Gemini study plans
#   PORT=8080 ./run.sh                serve on another port
#
# Data is kept in the Docker volume "learning-path-data" between runs.
# To start over:  docker volume rm learning-path-data
set -eu

cd -P -- "$(dirname -- "$0")"

if ! command -v docker >/dev/null 2>&1; then
  echo "Docker is not installed. Get it from https://docs.docker.com/get-docker/" >&2
  exit 1
fi
if ! docker info >/dev/null 2>&1; then
  echo "Docker is installed but not running. Start Docker and try again." >&2
  exit 1
fi

port="${PORT:-4000}"

echo "Building the image (the first build takes a few minutes)..."
docker build --tag learning-path .

if [ -n "${GEMINI_API_KEY:-}" ]; then
  echo "Gemini key found: study plans will be written by Gemini."
else
  echo "No GEMINI_API_KEY set: study plans will come from the skill graph."
fi
echo "Starting on http://localhost:${port} (stop with Ctrl+C)"

# A terminal only when there is one, so this also runs in CI or a script.
tty=""
if [ -t 0 ] && [ -t 1 ]; then tty="-it"; fi

# The key is passed by name only (-e GEMINI_API_KEY), so it never appears in
# the command line or the image.
exec docker run --rm $tty \
  --name learning-path \
  -p "${port}:4000" \
  -v learning-path-data:/data \
  -e PHX_HOST=localhost -e PHX_SCHEME=http -e PHX_URL_PORT="${port}" \
  -e GEMINI_API_KEY \
  -e GEMINI_MODEL \
  learning-path
