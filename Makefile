# dependencies
SQLITE_UNPREFIXED_VERSION = 3.49.2
SQLITE_VERSION = version-$(SQLITE_UNPREFIXED_VERSION)
SQLITE_MC_VERSION = 2.1.1
# SQLITE_TARBALL_URL = https://www.sqlite.org/src/tarball/sqlite.tar.gz?r=${SQLITE_VERSION}
SQLITE_TARBALL_URL = https://github.com/utelle/SQLite3MultipleCiphers/releases/download/v$(SQLITE_MC_VERSION)/sqlite3mc-$(SQLITE_MC_VERSION)-sqlite-$(SQLITE_UNPREFIXED_VERSION)-amalgamation.zip

BETTER_TRIGRAM_VERSION = 0.0.3
BETTER_TRIGRAM_URL = https://github.com/streetwriters/sqlite-better-trigram/archive/refs/tags/v$(BETTER_TRIGRAM_VERSION).zip

FTS5_HTML_VERSION = 0.0.4
FTS5_HTML_PREFIX = deps/sqlite3-fts5-html-$(FTS5_HTML_VERSION)
FTS5_HTML_URL = https://github.com/streetwriters/sqlite3-fts5-html/archive/refs/tags/v$(FTS5_HTML_VERSION).zip

EXTENSION_FUNCTIONS = extension-functions.c
EXTENSION_FUNCTIONS_URL = https://www.sqlite.org/contrib/download/extension-functions.c?get=25
EXTENSION_FUNCTIONS_SHA3 = ee39ddf5eaa21e1d0ebcbceeab42822dd0c4f82d8039ce173fd4814807faabfa

LEXBOR_VERSION = v2.4.0
LEXBOR_PATH = deps/lexbor
TARGET_LEXBOR=$(LEXBOR_PATH)/build/liblexbor_static.a

# source files
CFILES = \
	sqlite3.c \
	extension-functions.c \
	better-trigram.c \
	fts5-html.c \
	libauthorizer.c \
	libfunction.c \
	libmodule.c \
	libprogress.c \
	libvfs.c \
	$(CFILES_EXTRA)

JSFILES = \
	src/libauthorizer.js \
	src/libfunction.js \
	src/libmodule.js \
	src/libprogress.js \
	src/libvfs.js

vpath %.c src
vpath %.c deps
vpath %.c deps/$(SQLITE_VERSION)
vpath %.c deps/$(BETTER_TRIGRAM_VERSION)
vpath %.c $(FTS5_HTML_PREFIX)

EXPORTED_FUNCTIONS = src/exported_functions.json
EXPORTED_RUNTIME_METHODS = src/extra_exported_runtime_methods.json
ASYNCIFY_IMPORTS = src/asyncify_imports.json

# intermediate files
OBJ_FILES_DEBUG = $(patsubst %.c,tmp/obj/debug/%.o,$(CFILES))
OBJ_FILES_DIST = $(patsubst %.c,tmp/obj/dist/%.o,$(CFILES))

# build options
EMCC ?= emcc

CFLAGS_COMMON = \
	-I'deps/$(SQLITE_VERSION)' \
	-I'deps/$(BETTER_TRIGRAM_VERSION)' \
	-I'$(FTS5_HTML_PREFIX)' \
	-I'$(LEXBOR_PATH)/source' \
	-L$(LEXBOR_PATH)/build \
	-llexbor_static \
	-Wno-non-literal-null-conversion \
	$(CFLAGS_EXTRA)
CFLAGS_DEBUG = -g $(CFLAGS_COMMON)
CFLAGS_DIST =  -Oz -flto $(CFLAGS_COMMON)

EMFLAGS_COMMON = \
	-s ALLOW_MEMORY_GROWTH=1 \
	-s WASM=1 \
	-s INVOKE_RUN \
	-s ENVIRONMENT="web,worker" \
	-s STACK_SIZE=512KB \
	-s WASM_BIGINT=0 \
	$(EMFLAGS_EXTRA)

EMFLAGS_DEBUG = \
	-s ASSERTIONS=1 \
	-g -Oz \
	$(EMFLAGS_COMMON)

EMFLAGS_DIST = \
	-Oz \
	-flto \
	--closure 1 \
	$(EMFLAGS_COMMON)

LEXBOR_FLAGS = -I'$(LEXBOR_PATH)/source' \
	  -L$(LEXBOR_PATH)/build \
	  -llexbor-html_static \
	  -llexbor-core_static \
	  -llexbor-dom_static \
	  -llexbor-tag_static

EMFLAGS_INTERFACES = \
	-s EXPORTED_FUNCTIONS=@$(EXPORTED_FUNCTIONS) \
	-s EXPORTED_RUNTIME_METHODS=@$(EXPORTED_RUNTIME_METHODS)

EMFLAGS_LIBRARIES = \
	--js-library src/libauthorizer.js \
	--js-library src/libfunction.js \
	--js-library src/libmodule.js \
	--js-library src/libprogress.js \
	--js-library src/libvfs.js

EMFLAGS_ASYNCIFY_COMMON = \
	-s ASYNCIFY \
	-s ASYNCIFY_IMPORTS=@src/asyncify_imports.json

EMFLAGS_ASYNCIFY_DEBUG = \
	$(EMFLAGS_ASYNCIFY_COMMON) \
	-s ASYNCIFY_STACK_SIZE=24576

EMFLAGS_ASYNCIFY_DIST = \
	$(EMFLAGS_ASYNCIFY_COMMON) \
	-s ASYNCIFY_STACK_SIZE=16384

# https://www.sqlite.org/compile.html
WASQLITE_DEFINES = \
	-D__WASM__ \
	-DHAVE_CIPHER_AES_128_CBC=0 \
	-DHAVE_CIPHER_AES_256_CBC=0 \
	-DHAVE_CIPHER_SQLCIPHER=0 \
	-DHAVE_CIPHER_RC4=0 \
	-DHAVE_CIPHER_CHACHA20=1 \
	-DSQLITE_DEFAULT_MEMSTATUS=0 \
	-DSQLITE_DEFAULT_WAL_SYNCHRONOUS=1 \
	-DSQLITE_DQS=0 \
	-DSQLITE_LIKE_DOESNT_MATCH_BLOBS \
	-DSQLITE_MAX_EXPR_DEPTH=0 \
	-DSQLITE_OMIT_AUTOINIT \
	-DSQLITE_OMIT_DECLTYPE \
	-DSQLITE_OMIT_DEPRECATED \
	-DSQLITE_OMIT_LOAD_EXTENSION \
	-DSQLITE_OMIT_SHARED_CACHE \
	-DSQLITE_THREADSAFE=0 \
	-DSQLITE_USE_ALLOCA \
	-DSQLITE_ENABLE_BATCH_ATOMIC_WRITE \
	-DSQLITE_ENABLE_FTS5 \
	-DSQLITE_ENABLE_REGEXP \
	-DSQLITE_CORE \
	$(WASQLITE_EXTRA_DEFINES)

# directories
.PHONY: all
all: dist

.PHONY: clean
clean:
	rm -rf dist dist-xl debug tmp

.PHONY: spotless
spotless:
	rm -rf dist dist-xl debug tmp deps cache

## cache
.PHONY: clean-cache
clean-cache:
	rm -rf cache

cache/$(EXTENSION_FUNCTIONS):
	mkdir -p cache
	curl -LsSf '$(EXTENSION_FUNCTIONS_URL)' -o $@

## deps
.PHONY: clean-deps
clean-deps:
	rm -rf deps

deps/$(SQLITE_VERSION)/sqlite3.h deps/$(SQLITE_VERSION)/sqlite3.c:
	mkdir -p deps/$(SQLITE_VERSION)
	curl -LsS $(SQLITE_TARBALL_URL) | bsdtar -xzf - -C deps/$(SQLITE_VERSION)/
	mv deps/$(SQLITE_VERSION)/sqlite3mc_amalgamation.c deps/$(SQLITE_VERSION)/sqlite3.c
	mv deps/$(SQLITE_VERSION)/sqlite3mc_amalgamation.h deps/$(SQLITE_VERSION)/sqlite3.h
## mkdir -p deps/$(SQLITE_VERSION)
#	(cd deps/$(SQLITE_VERSION); make sqlite3.c=sqlite3mc_amalgamation.c sqlite3mc_amalgamation.c)

deps/$(EXTENSION_FUNCTIONS): cache/$(EXTENSION_FUNCTIONS)
	mkdir -p deps
	openssl dgst -sha3-256 -r cache/$(EXTENSION_FUNCTIONS) | awk '{print $$1}' > deps/sha3
	echo $(EXTENSION_FUNCTIONS_SHA3) | cmp - deps/sha3
	rm -rf deps/sha3 $@
	cp 'cache/$(EXTENSION_FUNCTIONS)' $@

deps/$(BETTER_TRIGRAM_VERSION)/better-trigram.h deps/$(BETTER_TRIGRAM_VERSION)/better-trigram.c:
	mkdir -p deps/$(BETTER_TRIGRAM_VERSION)
	curl -LsS $(BETTER_TRIGRAM_URL) | bsdtar -xzf - -C deps/$(BETTER_TRIGRAM_VERSION)/
	mv deps/$(BETTER_TRIGRAM_VERSION)/sqlite-better-trigram-$(BETTER_TRIGRAM_VERSION)/* deps/$(BETTER_TRIGRAM_VERSION)/
	cd deps/$(BETTER_TRIGRAM_VERSION); wget -q https://raw.githubusercontent.com/sqlite/sqlite/refs/tags/$(SQLITE_VERSION)/ext/fts5/fts5_unicode2.c

$(FTS5_HTML_PREFIX)/fts5-html.h $(FTS5_HTML_PREFIX)/fts5-html.c:
	mkdir -p $(FTS5_HTML_PREFIX)
	curl -LsS $(FTS5_HTML_URL) | bsdtar -xzf - -C $(FTS5_HTML_PREFIX)/
	mv $(FTS5_HTML_PREFIX)/sqlite3-fts5-html-$(FTS5_HTML_VERSION)/* $(FTS5_HTML_PREFIX)/

$(TARGET_LEXBOR):
	mkdir -p deps
	# git clone --depth 1 --branch $(LEXBOR_VERSION) https://github.com/lexbor/lexbor.git $(LEXBOR_PATH)
	cd $(LEXBOR_PATH) && \
	emcmake cmake -B build \
	    -DCMAKE_BUILD_TYPE=Release \
		-DLEXBOR_BUILD_STATIC=ON \
		-DLEXBOR_BUILD_SHARED=OFF \
		-DLEXBOR_BUILD_EXAMPLES=OFF \
		-DLEXBOR_BUILD_TESTS=OFF \
		-DLEXBOR_BUILD_SEPARATELY=ON \
		-DLEXBOR_OPTIMIZATION_LEVEL=-Oz && \
	emmake make -C build
	# cmake --build build --target lexbor_static
# deps/better-trigram/better-trigram.c:
# 	mkdir -p deps
# 	rm -rf deps/better-trigram
# 	git clone --depth=1 https://github.com/streetwriters/better-trigram.git deps/better-trigram
# 	cd deps/better-trigram; wget -q https://raw.githubusercontent.com/sqlite/sqlite/refs/tags/$(SQLITE_VERSION)/ext/fts5/fts5_unicode2.c

## tmp
.PHONY: clean-tmp
clean-tmp:
	rm -rf tmp

tmp/obj/debug/%.o: %.c
	mkdir -p tmp/obj/debug
	mkdir -p tmp/obj/debug/better-trigram
	mkdir -p tmp/obj/debug/sqlite3-fts5-html
	$(EMCC) $(CFLAGS_DEBUG) $(WASQLITE_DEFINES) $^ -c -o $@

tmp/obj/dist/%.o: %.c
	mkdir -p tmp/obj/dist
	mkdir -p tmp/obj/dist/better-trigram
	mkdir -p tmp/obj/dist/sqlite3-fts5-html
	$(EMCC) $(CFLAGS_DIST) $(WASQLITE_DEFINES) $^ -c -o $@


## debug
.PHONY: clean-debug
clean-debug:
	rm -rf debug

.PHONY: debug
debug: debug/wa-sqlite.mjs debug/wa-sqlite-async.mjs

debug/wa-sqlite.mjs: $(OBJ_FILES_DEBUG) $(JSFILES) $(EXPORTED_FUNCTIONS) $(EXPORTED_RUNTIME_METHODS) $(TARGET_LEXBOR)
	mkdir -p debug
	$(EMCC) $(EMFLAGS_DEBUG) \
	  $(EMFLAGS_INTERFACES) \
	  $(EMFLAGS_LIBRARIES) \
	  $(OBJ_FILES_DEBUG) -o $@

debug/wa-sqlite-async.mjs: $(OBJ_FILES_DEBUG) $(JSFILES) $(EXPORTED_FUNCTIONS) $(EXPORTED_RUNTIME_METHODS) $(ASYNCIFY_IMPORTS) $(TARGET_LEXBOR)
	mkdir -p debug
	$(EMCC) $(EMFLAGS_DEBUG) \
	  $(EMFLAGS_INTERFACES) \
	  $(EMFLAGS_LIBRARIES) \
	  $(EMFLAGS_ASYNCIFY_DEBUG) \
	  $(OBJ_FILES_DEBUG) -o $@

## dist
.PHONY: clean-dist
clean-dist:
	rm -rf dist

.PHONY: dist
dist: dist/wa-sqlite.mjs dist/wa-sqlite-async.mjs

dist/wa-sqlite.mjs: $(OBJ_FILES_DIST) $(JSFILES) $(EXPORTED_FUNCTIONS) $(EXPORTED_RUNTIME_METHODS) $(TARGET_LEXBOR)
	mkdir -p dist
	$(EMCC) $(EMFLAGS_DIST) \
	  $(EMFLAGS_INTERFACES) \
	  $(EMFLAGS_LIBRARIES) \
	  $(OBJ_FILES_DIST) \
	  $(LEXBOR_FLAGS) -o $@

dist/wa-sqlite-async.mjs: $(OBJ_FILES_DIST) $(JSFILES) $(EXPORTED_FUNCTIONS) $(EXPORTED_RUNTIME_METHODS) $(ASYNCIFY_IMPORTS) $(TARGET_LEXBOR)
	mkdir -p dist
	$(EMCC) $(EMFLAGS_DIST) \
	  $(EMFLAGS_INTERFACES) \
	  $(EMFLAGS_LIBRARIES) \
	  $(EMFLAGS_ASYNCIFY_DIST) \
	  $(OBJ_FILES_DIST) \
	  $(LEXBOR_FLAGS) -o $@
