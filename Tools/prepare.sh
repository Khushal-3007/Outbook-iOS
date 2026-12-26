set -euo pipefail
curl -fsSL --retry 3 https://github.com/yonaskolb/XcodeGen/releases/download/2.49.1/xcodegen.zip -o gen.zip
unzip -q gen.zip
mkdir Fish
curl -fsSL --retry 3 https://codeload.github.com/official-stockfish/Stockfish/tar.gz/68e1e9b3811e16cad014b590d7443b9063b3eb52 | tar xz -C Fish --strip-components 2 Stockfish-68e1e9b3811e16cad014b590d7443b9063b3eb52/src
mv Fish/main.cpp Fish/main.old
echo >> Fish/uci.cpp
cat Tools/adapter.inc >> Fish/uci.cpp
curl -fsSL --retry 3 https://raw.githubusercontent.com/official-stockfish/networks/master/nn-5af11540bbfe.nnue -o Resources/engine.nnue
echo "5af11540bbfefcb54e38c5dd000cab4b469dfa7599a1d55be5d2722c20a8929b  Resources/engine.nnue" | shasum -a 256 -c -
xcodegen/bin/xcodegen generate
