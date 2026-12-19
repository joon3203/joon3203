#!/bin/bash
cd "$(dirname "$0")"
export PATH="/opt/homebrew/bin:/usr/local/bin:$PATH"
if [ -s "$HOME/.nvm/nvm.sh" ]; then . "$HOME/.nvm/nvm.sh"; fi
if [ -z "$OPENAI_API_KEY" ]; then read -s -p "OpenAI API key (Enter = board only) > " OPENAI_API_KEY; echo; export OPENAI_API_KEY; fi
node server.cjs
