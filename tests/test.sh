cd "$(dirname "$0")/.."
LUNE=$(ls ~/.rokit/tool-storage/lune-org/lune/*/lune.exe | tail -1); PY=~/AppData/Local/Programs/Python/Python314/python.exe
rm -f tests/_*; OUT=$(timeout 60 "$LUNE" run tests/run 2>&1); CODE=$?; echo "$OUT" | tail -30
echo "$OUT" | grep -q "Stack Begin" && { echo "FAIL stray error above"; CODE=1; }
for f in tests/_*.json; do timeout 60 $PY tests/render.py $f ${f%.json}.png & done; wait
exit $CODE
