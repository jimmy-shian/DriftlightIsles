root="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
lock="$root/build/heavy.lock"
mkdir -p "$root/build"
waited=0
until mkdir "$lock" 2>/dev/null; do
	born=$(stat -c %Y "$lock" 2>/dev/null || date +%s)
	if [ $(( $(date +%s) - born )) -gt 720 ]; then
		rm -f "$lock/owner"
		rmdir "$lock" 2>/dev/null
		continue
	fi
	if [ "$waited" -ge "${HEAVY_WAIT:-540}" ]; then
		echo "HEAVY_BUSY $(cat "$lock/owner" 2>/dev/null)"
		exit 75
	fi
	sleep 2
	waited=$((waited + 2))
done
trap 'rm -f "$lock/owner"; rmdir "$lock" 2>/dev/null' EXIT
echo "$(date +%H:%M:%S) $*" > "$lock/owner"
"$@"
