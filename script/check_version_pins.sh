#!/usr/bin/env bash
# Fails if the Ruby/Node versions pinned in the Dockerfile drift from the
# versions in .ruby-version, .tool-versions and package.json.
set -eu

dockerfile_arg() {
  sed -n "s/^ARG $1=//p" Dockerfile | head -n 1
}

ruby_docker=$(dockerfile_arg RUBY_VERSION)
node_docker=$(dockerfile_arg NODE_VERSION)
ruby_file=$(tr -d '[:space:]' < .ruby-version)
node_tool=$(awk '$1 == "nodejs" { print $2 }' .tool-versions)
node_engines=$(sed -n 's/.*"node": "\([^"]*\)".*/\1/p' package.json | head -n 1)

status=0
check() {
  if [ "$2" != "$3" ]; then
    echo "Version mismatch: $1 ($2) != $4 ($3)"
    status=1
  fi
}

check "Dockerfile RUBY_VERSION" "$ruby_docker" "$ruby_file" ".ruby-version"
check "Dockerfile NODE_VERSION" "$node_docker" "$node_tool" ".tool-versions nodejs"
check "Dockerfile NODE_VERSION" "$node_docker" "$node_engines" "package.json engines.node"

[ "$status" -eq 0 ] && echo "Version pins are in sync (ruby $ruby_docker, node $node_docker)"
exit "$status"
