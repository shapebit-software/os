// Smart Turn's input, as its own code makes it with transformers'
// WhisperFeatureExtractor (chunk_length=8, do_normalize=True): the last 8 s,
// zero-mean and of unit variance, silence after, as Whisper's 80 log-mel
// features of 800 frames.

use std::f64::consts::PI;

use rustfft::FftPlanner;
use rustfft::num_complex::Complex;

use crate::RATE;

pub const TURN_SECONDS: usize = 8;
const N_FFT: usize = 400;
const HOP: usize = 160;
pub const MELS: usize = 80;
pub const FRAMES: usize = TURN_SECONDS * RATE / HOP;
const BINS: usize = N_FFT / 2 + 1;

fn to_mel(hz: f64) -> f64 {
    if hz >= 1000.0 {
        15.0 + (hz.max(1e-10) / 1000.0).ln() / (6.4f64.ln() / 27.0)
    } else {
        3.0 * hz / 200.0
    }
}

fn to_hz(mel: f64) -> f64 {
    if mel >= 15.0 {
        1000.0 * ((6.4f64.ln() / 27.0) * (mel - 15.0)).exp()
    } else {
        200.0 * mel / 3.0
    }
}

/// Whisper's 80 mel filters over 0 to 8 kHz, Slaney's scale and areas, by
/// frequency bin: [bin][mel].
pub fn mel_filters() -> Vec<[f64; MELS]> {
    let top = (RATE / 2) as f64;
    let (low, high) = (to_mel(0.0), to_mel(top));
    let points: Vec<f64> = (0..MELS + 2)
        .map(|i| to_hz(low + (high - low) * i as f64 / (MELS + 1) as f64))
        .collect();
    (0..BINS)
        .map(|bin| {
            let frequency = top * bin as f64 / (BINS - 1) as f64;
            let mut row = [0.0; MELS];
            for (mel, value) in row.iter_mut().enumerate() {
                let rising = (frequency - points[mel]) / (points[mel + 1] - points[mel]);
                let falling = (points[mel + 2] - frequency) / (points[mel + 2] - points[mel + 1]);
                *value = rising.min(falling).max(0.0) * 2.0 / (points[mel + 2] - points[mel]);
            }
            row
        })
        .collect()
}

/// The features of the last 8 s of `samples`, [mel][frame], row by row.
pub fn turn_features(samples: &[f32], filters: &[[f64; MELS]]) -> Vec<f32> {
    let length = RATE * TURN_SECONDS;
    let samples = &samples[samples.len().saturating_sub(length)..];
    // In single precision, as numpy does it for the extractor's float32 audio:
    // Smart Turn is quick to change its mind at the smallest difference.
    let count = samples.len().max(1) as f64;
    let mean = (samples.iter().map(|&s| f64::from(s)).sum::<f64>() / count) as f32;
    let variance = (samples.iter().map(|&s| f64::from(s - mean).powi(2)).sum::<f64>() / count) as f32;
    let scale = (variance + 1e-7).sqrt();
    let mut audio = vec![0.0; length];
    for (to, &from) in audio.iter_mut().zip(samples) {
        *to = f64::from((from - mean) / scale);
    }
    // Reflected at both ends by half a window, as numpy's "reflect" does.
    let half = N_FFT / 2;
    let padded: Vec<f64> = (0..length + 2 * half)
        .map(|i| {
            let at = i as isize - half as isize;
            let at = if at < 0 {
                -at
            } else if at >= length as isize {
                2 * (length as isize - 1) - at
            } else {
                at
            };
            audio[at as usize]
        })
        .collect();
    let window: Vec<f64> = (0..N_FFT)
        .map(|n| 0.5 - 0.5 * (2.0 * PI * n as f64 / N_FFT as f64).cos())
        .collect();
    let fft = FftPlanner::new().plan_fft_forward(N_FFT);
    let mut log = vec![0.0f64; MELS * FRAMES];
    let mut buffer = vec![Complex::new(0.0, 0.0); N_FFT];
    // The last frame is left out, as Whisper's extractor does.
    for frame in 0..FRAMES {
        let start = frame * HOP;
        for (n, value) in buffer.iter_mut().enumerate() {
            *value = Complex::new(padded[start + n] * window[n], 0.0);
        }
        fft.process(&mut buffer);
        for mel in 0..MELS {
            let energy: f64 = (0..BINS).map(|bin| buffer[bin].norm_sqr() * filters[bin][mel]).sum();
            log[mel * FRAMES + frame] = energy.max(1e-10).log10();
        }
    }
    let floor = log.iter().copied().fold(f64::NEG_INFINITY, f64::max) - 8.0;
    log.iter()
        .map(|&value| ((value.max(floor) + 4.0) / 4.0) as f32)
        .collect()
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn smart_turn_hears_the_features_whisper_makes() {
        // Against transformers' WhisperFeatureExtractor(chunk_length=8), as
        // Smart Turn's own code uses it, for 1.5 s of two tones: the same numbers.
        let tones: Vec<f32> = (0..RATE * 3 / 2)
            .map(|n| {
                let t = n as f64 / RATE as f64;
                (0.5 * (2.0 * PI * 440.0 * t).sin() + 0.2 * (2.0 * PI * 2500.0 * t).sin()) as f32
            })
            .collect();
        let got = turn_features(&tones, &mel_filters());
        assert_eq!(got.len(), MELS * FRAMES);
        let at = |mel: usize, frame: usize| (f64::from(got[mel * FRAMES + frame]) * 1e5).round() / 1e5;
        let expected = [
            ((0, 0), 1.20636),
            ((10, 5), 1.5584),
            ((40, 50), -0.35214),
            ((79, 99), -0.35214),
            ((20, 400), -0.35214),
        ];
        for ((mel, frame), value) in expected {
            assert_eq!(at(mel, frame), value, "({mel}, {frame})");
        }
        let mean = got.iter().map(|&v| f64::from(v)).sum::<f64>() / got.len() as f64;
        assert_eq!((mean * 1e5).round() / 1e5, -0.31416);
    }
}
