#!/bin/sh
# Check out ParaView's submodules and apply this branch's VTK patches.
# Safe to run again: patches that are already applied are skipped.
set -e
top="$(cd "$(dirname "$0")/.." && pwd)"
cd "$top"

git submodule update --init --recursive

for p in "$top"/anari-barney/vtk-patches/*.patch; do
  name="$(basename "$p")"
  if git -C VTK apply --reverse --check "$p" 2>/dev/null; then
    echo "already applied: $name"
  else
    git -C VTK apply "$p"
    echo "applied:         $name"
  fi
done
