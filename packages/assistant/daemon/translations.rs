// The assistant's words in the person's language, as Settings chose it
// (plumbing's translations).

use plumbing::translations::Translator;
use std::sync::LazyLock;

pub use plumbing::translations::current;

static WORDS: LazyLock<Translator> = LazyLock::new(|| Translator::new("assistant"));

/// A message of the assistant's, in the language of the moment.
pub fn tr(message: &str) -> String {
    WORDS.tr(message)
}
