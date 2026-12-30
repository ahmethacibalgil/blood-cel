#!/bin/sh
# Installs the package from Git into an empty project, as a user would. The workspace's own tests cannot see
# a missing permission or file there.
set -eu
here=$(cd "$(dirname "$0")/.." && pwd)
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT
mkdir "$work/repo" "$work/app"
cp -R "$here/core" "$work/repo/core"
cd "$work/repo"
git init -q
git add -A
git -c user.name=test -c user.email=test@example.invalid commit -qm test
# The flags of the command in the README, so that the two cannot drift apart.
flags=$(sed -n 's/^blood pkg add github:[^ ]*@\(v[0-9.]*\) /--tag \1 /p' "$here/README.md")
version=$(sed -n 's/^ *version: "\(.*\)"$/\1/p' "$here/core/package.blood")
case "$flags" in "--tag v$version "*) ;; *) echo "README and package.blood name different versions" >&2; exit 1 ;; esac
git tag "v$version"
cd "$work/app"
cat > package.blood <<'END'
Package { name: "app", entry: "app.main", toolchain: "0.0.26", caps: [.Stdio] }
END
cat > main.blood <<'END'
namespace app

pub fn main() -> u8 fails { cel.Error, std.sys.IoError } {
    let works = cel.compile("'an admin'.matches('admin$')")?.eval_bool(cel.Env.new())?
    provide { std.sys.Host } { std.sys.Stdio.write_out(if works { "it works\n" } else { "broken\n" })? }
    0
}
END
# shellcheck disable=SC2086
blood pkg add "file://$work/repo" $flags
blood check
test "$(blood run app.main)" = "it works"
echo "ok: installs from Git"
