#!/usr/bin/env bash
# reusable workflow が既定で使うツールの版すべてに、SHA-256 が登録されているかを照合する。
# 未登録の版は workflow 側では警告だけで通るため、ここで落とす。
set -euo pipefail
cd "$(dirname "${BASH_SOURCE[0]}")/.."

checked=0
failed=0
for file in .github/workflows/reusable-*.yml; do
  while read -r dep version; do
    [ -n "$dep" ] || continue
    for os in Linux Darwin; do
      checked=$((checked + 1))
      # 直前の renovate 注釈と対になっている行だけを数える（注釈が無いと更新されない）。
      if ! awk -v dep="depName=$dep" -v entry="v$version/$os)" '
        prev ~ /datasource=github-release-attachments / && index(prev " ", dep " ") &&
          $1 == entry && $2 ~ /^sha256="[0-9a-f]+"$/ && length($2) == 73 { found = 1 }
        { prev = $0 }
        END { exit !found }
      ' "$file"; then
        echo "::error file=$file::$dep $version ($os) の SHA-256 がありません。"
        failed=1
      fi
    done
  done < <(awk '
    /# renovate: datasource=github-releases / { sub(/.*depName=/, ""); dep = $1; next }
    dep != "" && $1 == "default:" { gsub(/"/, "", $2); print dep, $2; dep = "" }
  ' "$file")
done

if [ "$checked" -eq 0 ]; then
  echo "::error::検査対象のツールが見つかりません。renovate 注釈の書式を確認してください。"
  exit 1
fi
[ "$failed" -eq 0 ] || exit 1
echo "ok: $checked 件の SHA-256 が登録されています。"
