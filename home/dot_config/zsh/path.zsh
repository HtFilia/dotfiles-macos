# PATH order for every zsh, sourced by ~/.zshenv and again at the end of
# ~/.zprofile: /etc/zprofile (path_helper) and `brew shellenv` reorder PATH in
# login shells, and Homebrew's own rust must not shadow rustup's cargo.
# Re-sourcing is safe: each entry is removed, then put back in place.
typeset -U path PATH
_front=("$HOME/.local/bin" "$HOME/.cargo/bin" /opt/homebrew/opt/rustup/bin /opt/homebrew/bin /opt/homebrew/sbin)
export GOPATH="${GOPATH:-$HOME/go}"
export GOBIN="${GOBIN:-$GOPATH/bin}"
# Keg-only LLVM (clangd, lldb) comes last so Apple's clang stays the default.
_back=("$GOBIN" /opt/homebrew/opt/llvm/bin)
path=("${_front[@]}" "${(@)path:|_front}")
path=("${(@)path:|_back}" "${_back[@]}")
unset _front _back
export PATH
