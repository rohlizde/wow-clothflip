# Tests and lint run on the Mac with LuaJIT (Lua 5.1, as in the game). `make setup` once, then `make check`.
LUA_DIR := $(shell brew --prefix luajit)
ROCKS := luarocks --lua-dir=$(LUA_DIR) --lua-version=5.1 --tree=.rocks
ADDONS := /Applications/World of Warcraft/_forever_/Interface/AddOns
SAVED := /Applications/World of Warcraft/_forever_/WTF/Account

# The rocks live in .rocks/, so their Lua paths are set for each command.
RUN := eval "$$($(ROCKS) path)" &&

setup:
	brew install luajit luarocks
	$(ROCKS) install busted
	$(ROCKS) install luacheck

# The game loads the addon straight from this repository: edit, then /reload in the game.
# A copied folder already there is moved aside to ClothFlip.old, never deleted.
link:
	test -L "$(ADDONS)/ClothFlip" || test ! -e "$(ADDONS)/ClothFlip" || mv "$(ADDONS)/ClothFlip" "$(ADDONS)/ClothFlip.old"
	ln -sfn "$(CURDIR)/ClothFlip" "$(ADDONS)/ClothFlip"

lint:
	$(RUN) .rocks/bin/luacheck ClothFlip spec tools

test:
	$(RUN) .rocks/bin/busted

check: lint test

# Copy what /cf record captured in the game (saved at logout or /reload) into spec/traces/.
traces:
	$(RUN) luajit tools/extract_traces.lua spec/traces "$(SAVED)"/*/SavedVariables/ClothFlip.lua

.PHONY: setup link lint test check traces
