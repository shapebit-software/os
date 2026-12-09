// The portal's words in the person's language, as Settings chose it
// (plumbing's translations).

use plumbing::translations::Translator;
use std::sync::LazyLock;

static WORDS: LazyLock<Translator> = LazyLock::new(|| Translator::new("portal"));

/// A message of the portal's, in the language of the moment.
pub fn tr(message: &str) -> String {
    WORDS.tr(message)
}
