CMAKE_FLAGS ?= -j 6
CMAKE ?= cmake

TARGETS ?= rv32;rv64

export PATH:=$(CURDIR)/gapy/bin:$(PATH)

all: checkout build

checkout:
	git submodule update --recursive --init

.PHONY: build

build:
	# Change directory to curdir to avoid issue with symbolic links
	cd $(CURDIR) && $(CMAKE) -S . -B build -DCMAKE_BUILD_TYPE=RelWithDebInfo \
		-DCMAKE_INSTALL_PREFIX=install \
		-DGVSOC_MODULES="$(CURDIR)/core/models;$(CURDIR)/pulp;$(MODULES)" \
		-DGVSOC_TARGETS="${TARGETS}" \
		-DCMAKE_SKIP_INSTALL_RPATH=false

	cd $(CURDIR) && $(CMAKE) --build build $(CMAKE_FLAGS)
	cd $(CURDIR) && $(CMAKE) --install build


# Include the hwpe tutorial related make files
include docs/developer/tutorials/hwpe/helpers.mk
include docs/developer/tutorials/hwpe/tasks.mk
include docs/developer/tutorials/hwpe/solutions.mk


clean:
	rm -rf build install



######################################################################
## 				Make Targets for DRAMSys Integration 				##
######################################################################

SYSTEMC_VERSION := 2.3.4
SYSTEMC_GIT_URL := https://github.com/accellera-official/systemc.git
SYSTEMC_INSTALL_DIR := $(CURDIR)/third_party/systemc_install

drmasys_apply_patch:
	git submodule update --init --recursive
	if cd core && git apply --check ../add_dramsyslib_patches/gvsoc_core.patch 2>/dev/null; then \
		git apply ../add_dramsyslib_patches/gvsoc_core.patch;\
	fi
	if cd pulp && git apply --check ../add_dramsyslib_patches/gvsoc_pulp.patch 2>/dev/null; then \
		git apply ../add_dramsyslib_patches/gvsoc_pulp.patch;\
	fi


build-systemc: third_party/systemc_install/lib64/libsystemc.so.$(SYSTEMC_VERSION)

third_party/systemc_install/lib64/libsystemc.so.$(SYSTEMC_VERSION):
	mkdir -p $(SYSTEMC_INSTALL_DIR)
	cd third_party && \
	if [ ! -d systemc ]; then git clone $(SYSTEMC_GIT_URL); fi && \
	cd systemc && git fetch --tags && git checkout $(SYSTEMC_VERSION) && \
	mkdir -p build && cd build && \
	$(CMAKE) -DCMAKE_CXX_STANDARD=17 -DCMAKE_INSTALL_PREFIX=$(SYSTEMC_INSTALL_DIR) -DCMAKE_INSTALL_LIBDIR=lib64 .. && \
	$(MAKE) && $(MAKE) install

build-dramsys: build-systemc third_party/DRAMSys/libDRAMSys_Simulator.so

third_party/DRAMSys/libDRAMSys_Simulator.so: third_party/systemc_install/lib64/libsystemc.so.$(SYSTEMC_VERSION)
	SYSTEMC_HOME=$(SYSTEMC_INSTALL_DIR) $(MAKE) -C add_dramsyslib_patches/build_dynlib_from_github_dramsys5 \
		CMAKE="$(shell command -v $(CMAKE))" all
	mkdir -p third_party/DRAMSys
	cp add_dramsyslib_patches/build_dynlib_from_github_dramsys5/DRAMSys/build/lib/libDRAMSys_Simulator.so third_party/DRAMSys/

build-configs: core/models/memory/dramsys_configs/.gitignore

core/models/memory/dramsys_configs/.gitignore:
	cp -rf add_dramsyslib_patches/dramsys_configs core/models/memory/
	printf '*\n' > $@

dramsys_preparation: drmasys_apply_patch build-systemc build-dramsys build-configs

clean_dramsys_preparation:
	rm -rf third_party

######################################################################
## 				Snitch cluster testsuite			 				##
######################################################################

snitch_cluster:
	git clone git@github.com:pulp-platform/snitch_cluster.git -b gvsoc-ci
	cd snitch_cluster && git submodule update --recursive --init
	cd snitch_cluster/target/snitch_cluster && make DEBUG=ON OPENOCD_SEMIHOSTING=ON BIST=ON sw

snitch_cluster.test: snitch_cluster
	cd snitch_cluster/target/snitch_cluster && ./util/run.py sw/run.yaml --simulator gvsoc -j
