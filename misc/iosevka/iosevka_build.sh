#!/usr/bin/env bash
set -euo pipefail

script_dir="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
build_dir="${XDG_CACHE_HOME:-$HOME/.cache}/iosevka-build"
fonts_dir="${XDG_DATA_HOME:-$HOME/.local/share}/fonts"

usage() {
  echo "usage: $(basename "$0") [plan ...]"
  echo "  builds specified *.toml plans (or all plans in $script_dir if none given)"
}

if [[ "${1:-}" == "-h" || "${1:-}" == "--help" ]]; then
  usage
  exit 0
fi

plans=()
if (( $# > 0 )); then
  for arg in "$@"; do
    plan="${arg%.toml}"
    plan="$(basename "$plan")"
    if [[ ! -f "$script_dir/$plan.toml" ]]; then
      echo "plan not found: $plan (expected $script_dir/$plan.toml)" >&2
      exit 1
    fi
    plans+=("$plan")
  done
else
  shopt -s nullglob
  for toml in "$script_dir"/*.toml; do
    plans+=("$(basename "$toml" .toml)")
  done
  shopt -u nullglob
fi

if (( ${#plans[@]} == 0 )); then
  echo "no *.toml build plans found in $script_dir" >&2
  exit 1
fi

for plan in "${plans[@]}"; do
  if ! grep -qxF "[buildPlans.$plan]" "$script_dir/$plan.toml"; then
    echo "error: $plan.toml does not contain [buildPlans.$plan]" >&2
    exit 1
  fi
done

if command -v doas >/dev/null; then priv=doas; else priv=sudo; fi

declare -A pacman_deps=( [git]=git [node]=nodejs [npm]=npm [fc-cache]=fontconfig )
declare -A aur_deps=( [ttfautohint]=ttfautohint-cli )

missing_pacman=()
missing_aur=()
for cmd in "${!pacman_deps[@]}"; do
  command -v "$cmd" >/dev/null || missing_pacman+=("${pacman_deps[$cmd]}")
done
for cmd in "${!aur_deps[@]}"; do
  command -v "$cmd" >/dev/null || missing_aur+=("${aur_deps[$cmd]}")
done

if (( ${#missing_pacman[@]} + ${#missing_aur[@]} > 0 )); then
  echo "missing packages:"
  if (( ${#missing_pacman[@]} )); then echo "  pacman: ${missing_pacman[*]}"; fi
  if (( ${#missing_aur[@]} )); then echo "  aur:    ${missing_aur[*]}"; fi

  read -rp "install them? [y/N] " ans
  [[ $ans == [yY]* ]] || { echo "aborting.." >&2; exit 1; }

  if (( ${#missing_pacman[@]} )); then
    "$priv" pacman -S --needed "${missing_pacman[@]}"
  fi
  if (( ${#missing_aur[@]} )); then
    command -v yay >/dev/null || { echo "use yay (or install urself)" >&2; exit 1; }
    yay -S --needed "${missing_aur[@]}"
  fi
fi

if [[ ! -d "$build_dir/.git" ]]; then
  echo "cloning iosevka into $build_dir..."
  git clone --depth=1 https://github.com/be5invis/Iosevka.git "$build_dir"
else
  echo "updating iosevka in $build_dir..."
  git -C "$build_dir" pull --ff-only
fi

: > "$build_dir/private-build-plans.toml"
targets=()
for plan in "${plans[@]}"; do
  cat "$script_dir/$plan.toml" >> "$build_dir/private-build-plans.toml"
  printf '\n' >> "$build_dir/private-build-plans.toml"
  targets+=("ttf::$plan")
done

echo "building: ${plans[*]}..."
(
  cd "$build_dir"
  npm install
  npm run build -- "${targets[@]}"
)

for plan in "${plans[@]}"; do
  dest="$fonts_dir/$plan"
  mkdir -p "$dest"
  rm -f "$dest"/*.ttf
  cp "$build_dir/dist/$plan/TTF"/*.ttf "$dest/"
  echo "installed $plan -> $dest"
done

echo "refreshing font cache..."
fc-cache -f "$fonts_dir"
echo "done!"
