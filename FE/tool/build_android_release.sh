#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")/.."

mode="${1:-}"
if [[ "$mode" != "--test" && "$mode" != "--production" ]]; then
  echo "Usage: bash tool/build_android_release.sh --test|--production" >&2
  exit 2
fi
shift

# Flutter already prefers Android Studio's bundled JDK. Use it for Gradle too.
if [[ -z "${JAVA_HOME:-}" && -x "/Applications/Android Studio.app/Contents/jbr/Contents/Home/bin/java" ]]; then
  export JAVA_HOME="/Applications/Android Studio.app/Contents/jbr/Contents/Home"
fi
java_command="${JAVA_HOME:+$JAVA_HOME/bin/}java"
java_version="$("$java_command" -version 2>&1 | head -n 1)"
if [[ ! "$java_version" =~ version\ \"(17|21)\. ]]; then
  echo 'Set JAVA_HOME to JDK 17 or 21 before building (Gradle 8.14).' >&2
  exit 2
fi

if [[ "$mode" == "--production" ]]; then
  if [[ ! -f android/key.properties ]]; then
    echo 'Configure android/key.properties using key.properties.example first.' >&2
    exit 2
  fi
  # Dots cannot be used in shell variable names; pass the property through Gradle options.
  export GRADLE_OPTS="${GRADLE_OPTS:-} -Dorg.gradle.project.findit.requireReleaseSigning=true"
fi

flutter build apk --release "$@"
