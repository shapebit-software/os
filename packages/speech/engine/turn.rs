// Smart Turn (smart-turn.onnx), which hears from the voice whether the person
// is done, through ONNX Runtime's C API (models.h), Fedora's, which
// sherpa-onnx runs on too.

use std::ffi::{CStr, CString, c_char, c_void};
use std::path::Path;
use std::ptr::{null, null_mut};

use crate::THREADS;
use crate::features::{FRAMES, MELS};
use crate::recording::Judge;
use crate::sherpa::c;

/// What ONNX Runtime said went wrong, if anything; its status freed.
///
/// SAFETY: `status` is one that `api` returned.
unsafe fn failed(api: &c::OrtApi, status: *mut c::OrtStatus) -> Option<String> {
    if status.is_null() {
        return None;
    }
    unsafe {
        let message = CStr::from_ptr(api.GetErrorMessage.unwrap()(status))
            .to_string_lossy()
            .into_owned();
        api.ReleaseStatus.unwrap()(status);
        Some(message)
    }
}

/// Calls one of ONNX Runtime's functions, and returns from the caller with its
/// error, if it failed.
macro_rules! ort {
    ($api:expr, $function:ident($($argument:expr),* $(,)?)) => {
        if let Some(error) = failed($api, $api.$function.unwrap()($($argument),*)) {
            return Err(format!("{}: {error}", stringify!($function)));
        }
    };
}

struct SmartTurn {
    api: &'static c::OrtApi,
    session: *mut c::OrtSession,
    memory: *mut c::OrtMemoryInfo,
    output: CString,
}

impl SmartTurn {
    fn new(path: &Path) -> Result<SmartTurn, String> {
        // SAFETY: ONNX Runtime's own calls, each checked; what they make lives
        // as long as the engine.
        unsafe {
            let api = &*(*c::OrtGetApiBase()).GetApi.unwrap()(c::ORT_API_VERSION);
            let mut env = null_mut();
            ort!(
                api,
                CreateEnv(c::ORT_LOGGING_LEVEL_ERROR, c"smart-turn".as_ptr(), &mut env)
            );
            let mut options = null_mut();
            ort!(api, CreateSessionOptions(&mut options));
            ort!(api, SetInterOpNumThreads(options, 1));
            ort!(api, SetIntraOpNumThreads(options, THREADS));
            let model = CString::new(path.to_string_lossy().as_bytes()).map_err(|e| e.to_string())?;
            let mut session = null_mut();
            ort!(api, CreateSession(env, model.as_ptr(), options, &mut session));
            api.ReleaseSessionOptions.unwrap()(options);
            let mut memory = null_mut();
            ort!(
                api,
                CreateCpuMemoryInfo(c::OrtArenaAllocator, c::OrtMemTypeDefault, &mut memory)
            );
            // Its one output, by name, as Run takes it.
            let mut allocator = null_mut();
            ort!(api, GetAllocatorWithDefaultOptions(&mut allocator));
            let mut name: *mut c_char = null_mut();
            ort!(api, SessionGetOutputName(session, 0, allocator, &mut name));
            let output = CStr::from_ptr(name).to_owned();
            ort!(api, AllocatorFree(allocator, name.cast()));
            Ok(SmartTurn {
                api,
                session,
                memory,
                output,
            })
        }
    }

    fn run(&self, features: &mut [f32]) -> Result<f32, String> {
        let api = self.api;
        let shape = [1, MELS as i64, FRAMES as i64];
        // SAFETY: the input borrows `features` only for this run; the values
        // made are freed here.
        unsafe {
            let mut input = null_mut();
            ort!(
                api,
                CreateTensorWithDataAsOrtValue(
                    self.memory,
                    features.as_mut_ptr().cast::<c_void>(),
                    std::mem::size_of_val(features),
                    shape.as_ptr(),
                    shape.len(),
                    c::ONNX_TENSOR_ELEMENT_DATA_TYPE_FLOAT,
                    &mut input,
                )
            );
            let mut output = null_mut();
            let status = api.Run.unwrap()(
                self.session,
                null(),
                [c"input_features".as_ptr()].as_ptr(),
                [input.cast_const()].as_ptr(),
                1,
                [self.output.as_ptr()].as_ptr(),
                1,
                &mut output,
            );
            api.ReleaseValue.unwrap()(input);
            if let Some(error) = failed(api, status) {
                return Err(error);
            }
            let mut data: *mut c_void = null_mut();
            let read = failed(api, api.GetTensorMutableData.unwrap()(output, &mut data));
            let likely = if read.is_none() && !data.is_null() {
                Ok(*data.cast::<f32>())
            } else {
                Err(read.unwrap_or_default())
            };
            api.ReleaseValue.unwrap()(output);
            likely
        }
    }
}

impl Judge for SmartTurn {
    fn judge(&self, features: &mut [f32]) -> Option<f32> {
        self.run(features)
            .map_err(|error| eprintln!("speech-engine: Smart Turn: {error}"))
            .ok()
    }
}

/// Smart Turn, where its file is, and ONNX Runtime can load it.
pub fn load(models: &Path) -> Option<Box<dyn Judge>> {
    let path = models.join("smart-turn.onnx");
    if !path.is_file() {
        return None;
    }
    match SmartTurn::new(&path) {
        Ok(turn) => Some(Box::new(turn)),
        Err(error) => {
            eprintln!("speech-engine: Smart Turn: {error}");
            None
        }
    }
}
