root="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
sed -i 's/mipmaps\/generate=false/mipmaps\/generate=true/' "$root"/game/assets/ui/sandstone/*.import "$root"/game/assets/ui/sandstone/glyphs/*.import
