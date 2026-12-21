#!/usr/bin/env bash

COMPLETIONS_FOLDER="$HOME/.local/share/zsh/site-functions"
if [ ! -d "$COMPLETIONS_FOLDER" ]; then
    mkdir -p "$COMPLETIONS_FOLDER"
fi

if [ ! -f "$COMPLETIONS_FOLDER/_compress-pdf" ]; then
    cat > "$COMPLETIONS_FOLDER/_compress-pdf" <<'EOF'
#compdef compress-pdf

_compress-pdf() {
  _arguments -s \
    '(-l --level)'{-l,--level}'[compression level]:(screen ebook printer prepress):(screen ebook printer prepress)' \
    '(-h --help)'{-h,--help}'[show help]' \
    '1:input file:_files -g "*.pdf"' \
    '2:output file:_files -g "*.pdf"'
}
EOF
    echo "Written _compress-pdf"
else
    echo "_compress-pdf already exists"
fi
