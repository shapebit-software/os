# sherpa-onnx's C API, the library speech's engine runs it through
# (packages/speech), built from source against Fedora's onnxruntime. Upstream
# downloads its dependencies while it builds; they are Sources here, at the
# versions and hashes that its cmake/*.cmake pin (the build checks them), so
# the build runs offline and the source RPM holds all the code. Built and
# published by `dev external build` (tools/dev/external/external.py)
# (packages/repositories/README.md).

%global ver 2.0.1

Name:           sherpa-onnx
Version:        %{ver}
Release:        2%{?dist}
Summary:        Speech recognition, synthesis and voice activity detection with ONNX Runtime
# sherpa-onnx, kaldi-native-fbank, kaldi-decoder, kaldifst, simple-sentencepiece, openfst: Apache-2.0
# kissfft: BSD-3-Clause; hclust-cpp: BSD-2-Clause; utf8proc: MIT AND Unicode-DFS-2015
# nlohmann/json: MIT; Eigen: MPL-2.0
License:        Apache-2.0 AND BSD-3-Clause AND BSD-2-Clause AND MIT AND Unicode-DFS-2015 AND MPL-2.0
URL:            https://github.com/k2-fsa/sherpa-onnx
Source0:        %{url}/archive/refs/tags/v%{ver}.tar.gz#/sherpa-onnx-%{ver}.tar.gz
Source1:        https://github.com/csukuangfj/kaldi-native-fbank/archive/refs/tags/v1.22.4.tar.gz#/kaldi-native-fbank-1.22.4.tar.gz
Source2:        https://github.com/JuliaStrings/utf8proc/archive/refs/tags/v2.12.0.tar.gz#/utf8proc-2.12.0.tar.gz
Source3:        https://github.com/k2-fsa/kaldi-decoder/archive/refs/tags/v0.3.0.tar.gz#/kaldi-decoder-0.3.0.tar.gz
Source4:        https://github.com/pkufool/simple-sentencepiece/archive/refs/tags/v0.7.tar.gz#/simple-sentencepiece-0.7.tar.gz
Source5:        https://github.com/nlohmann/json/archive/refs/tags/v3.12.0.tar.gz#/json-3.12.0.tar.gz
Source6:        https://github.com/csukuangfj/hclust-cpp/archive/refs/tags/2026-02-25.tar.gz#/hclust-cpp-2026-02-25.tar.gz
Source8:        https://gitlab.com/libeigen/eigen/-/archive/5.0.1/eigen-5.0.1.tar.gz
Source9:        https://github.com/csukuangfj/openfst/archive/refs/tags/v1.8.5-2026-07-09.tar.gz#/openfst-1.8.5-2026-07-09.tar.gz
# kaldi-native-fbank's own dependency, from its cmake/kissfft.cmake
Source10:       https://github.com/mborgerding/kissfft/archive/febd4caeed32e33ad8b2e0bb5ea77542c40f18ec.zip#/kissfft-febd4caeed32e33ad8b2e0bb5ea77542c40f18ec.zip
# kaldi-decoder's own dependency, from its cmake/kaldifst.cmake
Source11:       https://github.com/k2-fsa/kaldifst/archive/refs/tags/v1.8.0.tar.gz#/kaldifst-1.8.0.tar.gz

BuildRequires:  cmake
BuildRequires:  gcc-c++
BuildRequires:  onnxruntime-devel
BuildRequires:  unzip
# What it bundles, so that the SBOM lists it (release/sbom/sbom.py): sherpa-onnx's
# core and these are linked into the library.
Provides:       bundled(kaldi-native-fbank) = 1.22.4
Provides:       bundled(kissfft) = 0^20250528gitfebd4ca
Provides:       bundled(utf8proc) = 2.12.0
Provides:       bundled(kaldi-decoder) = 0.3.0
Provides:       bundled(simple-sentencepiece) = 0.7
Provides:       bundled(json) = 3.12.0
Provides:       bundled(hclust-cpp) = 2026.02.25
Provides:       bundled(eigen3) = 5.0.1
Provides:       bundled(openfst) = 1.8.5
Provides:       bundled(kaldifst) = 1.8.0

%global _description %{expand:
sherpa-onnx runs speech recognition, speech synthesis, voice activity detection
and related models locally with ONNX Runtime.}

%description %_description
This is its C API's library.

%package devel
Summary:        The header of sherpa-onnx's C API
License:        Apache-2.0
Requires:       %{name}%{?_isa} = %{version}-%{release}

%description devel %_description
This is its C API's header, for programs built with it.

%prep
%autosetup -n sherpa-onnx-%{ver} -p1
# cmake/*.cmake take a dependency from the source directory when it is there.
cp -p %{SOURCE1} %{SOURCE2} %{SOURCE3} %{SOURCE4} %{SOURCE5} %{SOURCE6} %{SOURCE8} %{SOURCE9} %{SOURCE10} %{SOURCE11} .
# Each bundled library's license texts, for %%license.
extract() {
  local archive=$1 name=$2 top
  top=$(basename "$archive" .tar.gz)
  shift 2
  mkdir -p "licenses/$name"
  tar -xzf "$archive" -C "licenses/$name" --strip-components=1 "${@/#/$top/}"
}
extract %{SOURCE1} kaldi-native-fbank LICENSE
extract %{SOURCE2} utf8proc LICENSE.md
extract %{SOURCE3} kaldi-decoder LICENSE
extract %{SOURCE4} simple-sentencepiece LICENSE
extract %{SOURCE5} json LICENSE.MIT
extract %{SOURCE6} hclust-cpp LICENSE
extract %{SOURCE8} eigen COPYING.README COPYING.MPL2 COPYING.APACHE COPYING.BSD COPYING.MINPACK
extract %{SOURCE9} openfst COPYING
extract %{SOURCE11} kaldifst LICENSE
unzip -q %{SOURCE10} '*/COPYING' '*/LICENSES/BSD-3-Clause' -d licenses
mv licenses/kissfft-* licenses/kissfft
# A versioned name for the library, as shared libraries have (modified from
# upstream: this rule added).
echo 'set_target_properties(sherpa-onnx-c-api PROPERTIES VERSION %{ver} SOVERSION %{ver})' >>sherpa-onnx/c-api/CMakeLists.txt
# Link Fedora's onnxruntime where it is installed; do not copy it into the
# package (modified from upstream: this rule removed).
grep -q 'install(FILES ${onnxruntime_lib_files} DESTINATION lib)' cmake/onnxruntime.cmake
sed -i '/install(FILES ${onnxruntime_lib_files} DESTINATION lib)/d' cmake/onnxruntime.cmake

%build
export SHERPA_ONNXRUNTIME_INCLUDE_DIR=%{_includedir}/onnxruntime
export SHERPA_ONNXRUNTIME_LIB_DIR=%{_libdir}
# The C API's library, with sherpa-onnx's core and its dependencies inside and
# only the C API's names exported; no Python, demo programs, microphone or
# server.
%cmake -DBUILD_SHARED_LIBS=ON -DSHERPA_ONNX_ENABLE_C_API=ON -DSHERPA_ONNX_ENABLE_PYTHON=OFF \
  -DSHERPA_ONNX_ENABLE_BINARY=OFF -DSHERPA_ONNX_BUILD_C_API_EXAMPLES=OFF -DSHERPA_ONNX_ENABLE_PORTAUDIO=OFF \
  -DSHERPA_ONNX_ENABLE_WEBSOCKET=OFF -DSHERPA_ONNX_ENABLE_TESTS=OFF -DSHERPA_ONNX_ENABLE_CHECK=OFF
%cmake_build

%install
%cmake_install
mkdir -p %{buildroot}%{_libdir}
mv %{buildroot}%{_prefix}/lib/libsherpa-onnx-c-api.so* %{buildroot}%{_libdir}/
# Its C++ API, which nothing here uses, and its pkg-config file, which
# upstream installs at the prefix's top and names its static libraries in.
rm %{buildroot}%{_prefix}/lib/libsherpa-onnx-cxx-api.so %{buildroot}%{_includedir}/sherpa-onnx/c-api/cxx-api.h \
  %{buildroot}%{_prefix}/sherpa-onnx.pc

%check
# A program built with the header runs with the library.
printf '#include <stdio.h>\n#include "sherpa-onnx/c-api/c-api.h"\nint main(void) { puts(SherpaOnnxGetVersionStr()); return 0; }\n' >version.c
gcc -I%{buildroot}%{_includedir} version.c -L%{buildroot}%{_libdir} -lsherpa-onnx-c-api -o version
test "$(LD_LIBRARY_PATH=%{buildroot}%{_libdir} ./version)" = %{ver}

%files
%license LICENSE
%license licenses/*
%{_libdir}/libsherpa-onnx-c-api.so.%{ver}

%files devel
%{_libdir}/libsherpa-onnx-c-api.so
%{_includedir}/sherpa-onnx/

%changelog
* Mon Dec 07 2026 ShapeBit <noreply@shapebit.software> - 2.0.1-2
- The C API's library and header, for speech's Rust engine, in place of the Python package

* Mon Nov 16 2026 ShapeBit <noreply@shapebit.software> - 2.0.1-1
- First build
