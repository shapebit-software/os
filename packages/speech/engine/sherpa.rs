// The models, through sherpa-onnx's C API (models.h): Parakeet, which writes
// phrases down, and Silero, which finds where they end; and Smart Turn (turn.rs).

use std::ffi::{CStr, CString};
use std::path::Path;

use crate::recording::{Detector, Models, Recognizer};
use crate::{LONGEST_PHRASE, PAUSE, RATE, THREADS, WINDOW};

#[allow(
    dead_code,
    non_camel_case_types,
    non_snake_case,
    non_upper_case_globals,
    unsafe_op_in_unsafe_fn
)]
pub mod c {
    include!(concat!(env!("OUT_DIR"), "/models.rs"));
}

fn text(value: &str) -> CString {
    CString::new(value).unwrap()
}

fn file(models: &Path, name: &str) -> CString {
    text(&models.join(name).to_string_lossy())
}

struct Parakeet(*const c::SherpaOnnxOfflineRecognizer);

impl Recognizer for Parakeet {
    fn write_down(&self, samples: &[f32]) -> String {
        if samples.is_empty() {
            return String::new();
        }
        // SAFETY: the recognizer lives as long as the engine; the stream and
        // its result are freed here, after their text is copied.
        unsafe {
            let stream = c::SherpaOnnxCreateOfflineStream(self.0);
            c::SherpaOnnxAcceptWaveformOffline(stream, RATE as i32, samples.as_ptr(), samples.len() as i32);
            c::SherpaOnnxDecodeOfflineStream(self.0, stream);
            let result = c::SherpaOnnxGetOfflineStreamResult(stream);
            let said = if result.is_null() || (*result).text.is_null() {
                String::new()
            } else {
                CStr::from_ptr((*result).text).to_string_lossy().trim().to_string()
            };
            c::SherpaOnnxDestroyOfflineRecognizerResult(result);
            c::SherpaOnnxDestroyOfflineStream(stream);
            said
        }
    }
}

struct Silero(*const c::SherpaOnnxVoiceActivityDetector);

impl Detector for Silero {
    fn accept(&mut self, window: &[f32]) {
        // SAFETY: the detector is ours until dropped; the samples are copied.
        unsafe { c::SherpaOnnxVoiceActivityDetectorAcceptWaveform(self.0, window.as_ptr(), window.len() as i32) }
    }
    fn empty(&self) -> bool {
        // SAFETY: as above.
        unsafe { c::SherpaOnnxVoiceActivityDetectorEmpty(self.0) != 0 }
    }
    fn front(&self) -> (usize, usize) {
        // SAFETY: called only when it is not empty; the segment is freed here.
        unsafe {
            let segment = c::SherpaOnnxVoiceActivityDetectorFront(self.0);
            let front = ((*segment).start.max(0) as usize, (*segment).n.max(0) as usize);
            c::SherpaOnnxDestroySpeechSegment(segment);
            front
        }
    }
    fn pop(&mut self) {
        // SAFETY: as above.
        unsafe { c::SherpaOnnxVoiceActivityDetectorPop(self.0) }
    }
    fn detected(&self) -> bool {
        // SAFETY: as above.
        unsafe { c::SherpaOnnxVoiceActivityDetectorDetected(self.0) != 0 }
    }
    fn flush(&mut self) {
        // SAFETY: as above.
        unsafe { c::SherpaOnnxVoiceActivityDetectorFlush(self.0) }
    }
}

impl Drop for Silero {
    fn drop(&mut self) {
        // SAFETY: ours, and not used again.
        unsafe { c::SherpaOnnxDestroyVoiceActivityDetector(self.0) }
    }
}

/// Parakeet, and a way to make Silero, which keeps what it heard, for each
/// recording; and Smart Turn, where its file is.
pub fn load(models: &Path) -> Result<Models, String> {
    let (encoder, decoder, joiner, tokens) = (
        file(models, "encoder.int8.onnx"),
        file(models, "decoder.int8.onnx"),
        file(models, "joiner.int8.onnx"),
        file(models, "tokens.txt"),
    );
    let (model_type, method, provider) = (text("nemo_transducer"), text("greedy_search"), text("cpu"));
    let mut config = c::SherpaOnnxOfflineRecognizerConfig::default();
    config.feat_config.sample_rate = RATE as i32;
    config.feat_config.feature_dim = 80;
    config.model_config.transducer.encoder = encoder.as_ptr();
    config.model_config.transducer.decoder = decoder.as_ptr();
    config.model_config.transducer.joiner = joiner.as_ptr();
    config.model_config.tokens = tokens.as_ptr();
    config.model_config.num_threads = THREADS;
    config.model_config.provider = provider.as_ptr();
    config.model_config.model_type = model_type.as_ptr();
    config.decoding_method = method.as_ptr();
    // SAFETY: the configuration's strings live until it is read, which copies them.
    let recognizer = unsafe { c::SherpaOnnxCreateOfflineRecognizer(&config) };
    if recognizer.is_null() {
        return Err(format!("no speech model in {}", models.display()));
    }
    let silero = file(models, "silero_vad_v5.onnx");
    if !models.join("silero_vad_v5.onnx").is_file() {
        return Err(format!("no voice activity model in {}", models.display()));
    }
    let detector = move || -> Box<dyn Detector> {
        let mut config = c::SherpaOnnxVadModelConfig::default();
        config.silero_vad.model = silero.as_ptr();
        config.silero_vad.min_silence_duration = PAUSE as f32;
        config.silero_vad.max_speech_duration = LONGEST_PHRASE as f32;
        config.silero_vad.window_size = WINDOW as i32;
        config.sample_rate = RATE as i32;
        config.num_threads = 1;
        // SAFETY: as above.
        Box::new(Silero(unsafe {
            c::SherpaOnnxCreateVoiceActivityDetector(&config, (LONGEST_PHRASE * 4) as f32)
        }))
    };
    Ok(Models {
        recognizer: Box::new(Parakeet(recognizer)),
        detector: Box::new(detector),
        turn: crate::turn::load(models),
    })
}
