// What dictation does to the words before they go in.

use std::sync::LazyLock;

use regex::{Captures, Regex};

/// No space goes between these, before the cursor, and the text.
const NO_SPACE_AFTER: &str = "([{\"'«„“‘/-";

/// Punctuation said as a word, in Polish and English, as dictation does
/// elsewhere: its mark in place of the word, and of the marks the engine put
/// around it. Not "period", a common English word; nor "new line", as
/// dictation never inserts a line's end.
const SPOKEN_MARKS: [(&str, &str); 12] = [
    ("znak zapytania", "?"),
    ("question mark", "?"),
    ("wykrzyknik", "!"),
    ("exclamation mark", "!"),
    ("przecinek", ","),
    ("comma", ","),
    ("kropka", "."),
    ("full stop", "."),
    ("dwukropek", ":"),
    ("colon", ":"),
    ("średnik", ";"),
    ("semicolon", ";"),
];

static MARK: LazyLock<Regex> = LazyLock::new(|| {
    let words: Vec<String> = SPOKEN_MARKS.iter().map(|(word, _)| regex::escape(word)).collect();
    Regex::new(&format!(r"(?i)[\s,.;:!?]*\b({})\b[\s,.;:!?]*", words.join("|"))).expect("the marks' pattern")
});
static SENTENCE: LazyLock<Regex> = LazyLock::new(|| Regex::new(r"([.!?] )(\w)").expect("a sentence's end"));

/// One line of text, for a field or a terminal: no control characters pass.
pub fn clean(said: &str) -> String {
    let said: String = said.chars().map(|c| if c.is_control() { ' ' } else { c }).collect();
    said.split_whitespace().collect::<Vec<_>>().join(" ")
}

/// The text with punctuation said as words written as marks, and a capital
/// after a sentence's end. At the very start, as in "kropka nad i", nothing
/// comes before for a mark to end: there the word stays.
pub fn punctuated(said: &str) -> String {
    let marked = MARK.replace_all(said, |found: &Captures| {
        let whole = found.get(0).expect("a match");
        if whole.start() == 0 {
            return whole.as_str().to_string();
        }
        let word = found[1].to_lowercase();
        let mark = SPOKEN_MARKS.iter().find(|(w, _)| *w == word).map_or("", |(_, m)| m);
        format!("{mark} ")
    });
    SENTENCE
        .replace_all(marked.trim(), |found: &Captures| {
            format!("{}{}", &found[1], found[2].to_uppercase())
        })
        .into_owned()
}

/// The text with the space the field needs before it, after `last`, the
/// character before the cursor, if any.
pub fn spaced(last: Option<char>, text: &str) -> String {
    match last {
        Some(c) if !c.is_whitespace() && !NO_SPACE_AFTER.contains(c) => format!(" {text}"),
        _ => text.to_string(),
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn punctuation_said_as_a_word_is_written_as_its_mark() {
        let cases = [
            (
                "Cześć Marku przecinek dzięki za wiadomość kropka spotkajmy się jutro",
                "Cześć Marku, dzięki za wiadomość. Spotkajmy się jutro",
            ),
            // The marks the engine put around the word go with it.
            (
                "Cześć Marku, przecinek, dzięki. Kropka. Do jutra znak zapytania",
                "Cześć Marku, dzięki. Do jutra?",
            ),
            (
                "See you tomorrow full stop thanks comma Anna",
                "See you tomorrow. Thanks, Anna",
            ),
            ("Uwaga dwukropek jutro wolne wykrzyknik", "Uwaga: jutro wolne!"),
            ("Ok średnik dalej", "Ok; dalej"),
            // At the start, a word, not a mark; and "period" is a word, always.
            ("Kropka nad i", "Kropka nad i"),
            ("For a period of time", "For a period of time"),
            ("Nothing said aloud.", "Nothing said aloud."),
        ];
        for (said, written) in cases {
            assert_eq!(punctuated(said), written, "{said}");
        }
    }

    #[test]
    fn control_characters_and_line_ends_never_pass() {
        assert_eq!(clean(" one\ntwo\u{1b}[31m\tthree "), "one two [31m three");
    }

    #[test]
    fn a_space_goes_where_the_field_needs_one() {
        assert_eq!(spaced(Some('o'), "text"), " text");
        assert_eq!(spaced(Some(' '), "text"), "text");
        assert_eq!(spaced(Some('('), "text"), "text");
        assert_eq!(spaced(None, "text"), "text");
    }
}
