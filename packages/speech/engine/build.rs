// With the sherpa backend, the C APIs of sherpa-onnx and ONNX Runtime, as
// installed (models.h), for sherpa.rs and turn.rs.

fn main() {
    #[cfg(feature = "sherpa")]
    {
        println!("cargo:rerun-if-changed=engine/models.h");
        println!("cargo:rustc-link-lib=sherpa-onnx-c-api");
        println!("cargo:rustc-link-lib=onnxruntime");
        let out = std::path::PathBuf::from(std::env::var("OUT_DIR").unwrap()).join("models.rs");
        bindgen::Builder::default()
            .header("engine/models.h")
            .clang_arg("-I/usr/include/onnxruntime")
            .allowlist_function("SherpaOnnx.*|OrtGetApiBase")
            .allowlist_var("ORT_API_VERSION")
            .prepend_enum_name(false)
            .derive_default(true)
            .generate()
            .expect("the C APIs of sherpa-onnx and ONNX Runtime")
            .write_to_file(out)
            .unwrap();
    }
}
