# dependencies
SQLITE_UNPREFIXED_VERSION = 3.54.1
SQLITE_VERSION = version-$(SQLITE_UNPREFIXED_VERSION)
SQLITE_MC_VERSION = 2.7.1
SQLITE_TARBALL_URL = https://github.com/utelle/SQLite3MultipleCiphers/releases/download/v$(SQLITE_MC_VERSION)/sqlite3mc-$(SQLITE_MC_VERSION)-sqlite-$(SQLITE_UNPREFIXED_VERSION)-amalgamation.zip

BETTER_TRIGRAM_VERSION = 0.0.3
BETTER_TRIGRAM_URL = https://github.com/streetwriters/sqlite-better-trigram/archive/refs/tags/v$(BETTER_TRIGRAM_VERSION).zip

FTS5_HTML_VERSION = 0.0.7
FTS5_HTML_PREFIX = deps/sqlite3-fts5-html-$(FTS5_HTML_VERSION)
FTS5_HTML_URL = https://github.com/streetwriters/sqlite3-fts5-html/archive/refs/tags/v$(FTS5_HTML_VERSION).zip

LEXBOR_VERSION = v2.4.0
LEXBOR_PATH = deps/lexbor
TARGET_LEXBOR = $(LEXBOR_PATH)/build/liblexbor_static.a

EXTENSION_FUNCTIONS = extension-functions.c
EXTENSION_FUNCTIONS_URL = https://www.sqlite.org/contrib/download/extension-functions.c?get=25
EXTENSION_FUNCTIONS_SHA3 = ee39ddf5eaa21e1d0ebcbceeab42822dd0c4f82d8039ce173fd4814807faabfa

# source files
CFILES = \
	sqlite3.c \
	extension-functions.c \
	better-trigram.c \
	fts5-html.c \
	main.c \
	libauthorizer.c \
	libfunction.c \
	libhook.c \
	libprogress.c \
	libvfs.c \
	$(CFILES_EXTRA)

JSFILES = \
	src/libauthorizer.js \
	src/libfunction.js \
	src/libhook.js \
	src/libprogress.js \
	src/libvfs.js

vpath %.c src
vpath %.c deps
vpath %.c deps/$(SQLITE_VERSION)
vpath %.c deps/$(BETTER_TRIGRAM_VERSION)
vpath %.c $(FTS5_HTML_PREFIX)

EXPORTED_FUNCTIONS = src/exported_functions.json
EXPORTED_RUNTIME_METHODS = src/extra_exported_runtime_methods.json
JSPI_EXPORTS = src/jspi_exports.json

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
	-Wno-non-literal-null-conversion \
	-DSQLITE_EXPERIMENTAL_PRAGMA_20251114 \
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
	$(EMFLAGS_COMMON)

LEXBOR_FLAGS = \
	-L$(LEXBOR_PATH)/build \
	-llexbor-html_static \
	-llexbor-core_static \
	-llexbor-dom_static \
	-llexbor-tag_static

EMFLAGS_INTERFACES = \
	-s EXPORTED_FUNCTIONS=@$(EXPORTED_FUNCTIONS) \
	-s EXPORTED_RUNTIME_METHODS=@$(EXPORTED_RUNTIME_METHODS)

EMFLAGS_LIBRARIES = \
	--js-library src/libadapters.js \
	--post-js src/libauthorizer.js \
	--post-js src/libfunction.js \
	--post-js src/libhook.js \
	--post-js src/libprogress.js \
	--post-js src/libvfs.js

EMFLAGS_ASYNCIFY_COMMON = \
	-s ASYNCIFY

EMFLAGS_ASYNCIFY_DEBUG = \
	$(EMFLAGS_ASYNCIFY_COMMON) \
	-s ASYNCIFY_STACK_SIZE=24576

EMFLAGS_ASYNCIFY_DIST = \
	$(EMFLAGS_ASYNCIFY_COMMON) \
	-s ASYNCIFY_STACK_SIZE=16384

EMFLAGS_JSPI = \
	-s JSPI \
	-s JSPI_EXPORTS=@src/jspi_exports.json

# https://www.sqlite.org/compile.html
WASQLITE_DEFINES = \
	-D__WASM__ \
	-DHAVE_CIPHER_AES_128_CBC=0 \
	-DHAVE_CIPHER_AES_256_CBC=0 \
	-DHAVE_CIPHER_SQLCIPHER=0 \
	-DHAVE_CIPHER_RC4=0 \
	-DHAVE_CIPHER_ASCON128=0 \
	-DHAVE_CIPHER_AEGIS=0 \
	-DHAVE_CIPHER_CHACHA20=1 \
	-DSQLITE_ENABLE_FTS5 \
	-DSQLITE_ENABLE_REGEXP \
	-DSQLITE_CORE \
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
	$(WASQLITE_EXTRA_DEFINES)

# directories
.PHONY: all
all: dist

.PHONY: clean
clean:
	rm -rf dist debug tmp

.PHONY: spotless
spotless:
	rm -rf dist debug tmp deps cache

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
	curl -LsSf $(SQLITE_TARBALL_URL) | bsdtar -xzf - -C deps/$(SQLITE_VERSION)/
	mv deps/$(SQLITE_VERSION)/sqlite3mc_amalgamation.c deps/$(SQLITE_VERSION)/sqlite3.c
	mv deps/$(SQLITE_VERSION)/sqlite3mc_amalgamation.h deps/$(SQLITE_VERSION)/sqlite3.h

deps/$(BETTER_TRIGRAM_VERSION)/better-trigram.h deps/$(BETTER_TRIGRAM_VERSION)/better-trigram.c:
	mkdir -p deps/$(BETTER_TRIGRAM_VERSION)
	curl -LsSf $(BETTER_TRIGRAM_URL) | bsdtar -xzf - -C deps/$(BETTER_TRIGRAM_VERSION)/
	mv deps/$(BETTER_TRIGRAM_VERSION)/sqlite-better-trigram-$(BETTER_TRIGRAM_VERSION)/* deps/$(BETTER_TRIGRAM_VERSION)/
	curl -LsSf https://raw.githubusercontent.com/sqlite/sqlite/refs/tags/$(SQLITE_VERSION)/ext/fts5/fts5_unicode2.c -o deps/$(BETTER_TRIGRAM_VERSION)/fts5_unicode2.c

$(FTS5_HTML_PREFIX)/fts5-html.h $(FTS5_HTML_PREFIX)/fts5-html.c:
	mkdir -p $(FTS5_HTML_PREFIX)
	curl -LsSf $(FTS5_HTML_URL) | bsdtar -xzf - -C $(FTS5_HTML_PREFIX)/
	mv $(FTS5_HTML_PREFIX)/sqlite3-fts5-html-$(FTS5_HTML_VERSION)/* $(FTS5_HTML_PREFIX)/

$(LEXBOR_PATH)/CMakeLists.txt:
	mkdir -p deps
	git clone --depth 1 --branch $(LEXBOR_VERSION) https://github.com/lexbor/lexbor.git $(LEXBOR_PATH)

$(TARGET_LEXBOR): $(LEXBOR_PATH)/CMakeLists.txt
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

deps/$(EXTENSION_FUNCTIONS): cache/$(EXTENSION_FUNCTIONS)
	mkdir -p deps
	openssl dgst -sha3-256 -r cache/$(EXTENSION_FUNCTIONS) | awk '{print $$1}' > deps/sha3
	echo $(EXTENSION_FUNCTIONS_SHA3) | cmp deps/sha3
	rm -rf deps/sha3 $@
	cp 'cache/$(EXTENSION_FUNCTIONS)' $@

## tmp
.PHONY: clean-tmp
clean-tmp:
	rm -rf tmp

tmp/obj/debug/%.o: %.c
	mkdir -p tmp/obj/debug
	$(EMCC) $(CFLAGS_DEBUG) $(WASQLITE_DEFINES) $^ -c -o $@

tmp/obj/dist/%.o: %.c
	mkdir -p tmp/obj/dist
	$(EMCC) $(CFLAGS_DIST) $(WASQLITE_DEFINES) $^ -c -o $@


# fts5-html.c includes lexbor headers.
tmp/obj/debug/fts5-html.o tmp/obj/dist/fts5-html.o: | $(LEXBOR_PATH)/CMakeLists.txt

## debug
.PHONY: clean-debug
clean-debug:
	rm -rf debug

.PHONY: debug
debug: debug/wa-sqlite.mjs debug/wa-sqlite-async.mjs debug/wa-sqlite-jspi.mjs

debug/wa-sqlite.mjs: $(OBJ_FILES_DEBUG) $(JSFILES) $(EXPORTED_FUNCTIONS) $(EXPORTED_RUNTIME_METHODS) $(TARGET_LEXBOR)
	mkdir -p debug
	$(EMCC) $(EMFLAGS_DEBUG) \
	  $(EMFLAGS_INTERFACES) \
	  $(EMFLAGS_LIBRARIES) \
	  $(OBJ_FILES_DEBUG) \
	  $(LEXBOR_FLAGS) -o $@

debug/wa-sqlite-async.mjs: $(OBJ_FILES_DEBUG) $(JSFILES) $(EXPORTED_FUNCTIONS) $(EXPORTED_RUNTIME_METHODS) $(TARGET_LEXBOR)
	mkdir -p debug
	$(EMCC) $(EMFLAGS_DEBUG) \
	  $(EMFLAGS_INTERFACES) \
	  $(EMFLAGS_LIBRARIES) \
	  $(EMFLAGS_ASYNCIFY_DEBUG) \
	  $(OBJ_FILES_DEBUG) \
	  $(LEXBOR_FLAGS) -o $@

debug/wa-sqlite-jspi.mjs: $(OBJ_FILES_DEBUG) $(JSFILES) $(EXPORTED_FUNCTIONS) $(EXPORTED_RUNTIME_METHODS) $(TARGET_LEXBOR)
	mkdir -p debug
	$(EMCC) $(EMFLAGS_DEBUG) \
	  $(EMFLAGS_INTERFACES) \
	  $(EMFLAGS_LIBRARIES) \
	  $(EMFLAGS_JSPI) \
	  $(OBJ_FILES_DEBUG) \
	  $(LEXBOR_FLAGS) -o $@

## dist
.PHONY: clean-dist
clean-dist:
	rm -rf dist

.PHONY: dist
dist: dist/wa-sqlite.mjs dist/wa-sqlite-async.mjs dist/wa-sqlite-jspi.mjs

dist/wa-sqlite.mjs: $(OBJ_FILES_DIST) $(JSFILES) $(EXPORTED_FUNCTIONS) $(EXPORTED_RUNTIME_METHODS) $(TARGET_LEXBOR)
	mkdir -p dist
	$(EMCC) $(EMFLAGS_DIST) \
	  $(EMFLAGS_INTERFACES) \
	  $(EMFLAGS_LIBRARIES) \
	  $(OBJ_FILES_DIST) \
	  $(LEXBOR_FLAGS) -o $@

dist/wa-sqlite-async.mjs: $(OBJ_FILES_DIST) $(JSFILES) $(EXPORTED_FUNCTIONS) $(EXPORTED_RUNTIME_METHODS) $(TARGET_LEXBOR)
	mkdir -p dist
	$(EMCC) $(EMFLAGS_DIST) \
	  $(EMFLAGS_INTERFACES) \
	  $(EMFLAGS_LIBRARIES) \
	  $(EMFLAGS_ASYNCIFY_DIST) \
	  $(OBJ_FILES_DIST) \
	  $(LEXBOR_FLAGS) -o $@

dist/wa-sqlite-jspi.mjs: $(OBJ_FILES_DIST) $(JSFILES) $(EXPORTED_FUNCTIONS) $(EXPORTED_RUNTIME_METHODS) $(TARGET_LEXBOR)
	mkdir -p dist
	$(EMCC) $(EMFLAGS_DIST) \
	  $(EMFLAGS_INTERFACES) \
	  $(EMFLAGS_LIBRARIES) \
	  $(EMFLAGS_JSPI) \
	  $(OBJ_FILES_DIST) \
	  $(LEXBOR_FLAGS) -o $@
