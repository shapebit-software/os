// What hear makes of the words the engine writes down.

/// Words after which the person is not done, in Polish and English: those
/// that join or lead on, and the sounds of thinking.
const LEADING: &[&str] = &[
    "i", "a", "ale", "że", "żeby", "bo", "lub", "albo", "oraz", "czy", "który", "która", "które", "którego", "gdy",
    "kiedy", "jeśli", "jeżeli", "aby", "więc", "ani", "niż", "jak", "w", "we", "z", "ze", "na", "do", "o", "od", "dla",
    "po", "przez", "za", "przy", "u", "pod", "nad", "mój", "moja", "moje", "twój", "yyy", "eee", "hmm", "znaczy",
    "and", "or", "but", "so", "because", "that", "which", "who", "the", "an", "to", "of", "in", "on", "at", "for",
    "with", "from", "if", "when", "my", "your", "um", "uh", "er",
];

/// One line of text, for a field or a terminal: no control characters pass.
/// With no letter or digit, it is nothing: a model makes "." or "Mm" of noise.
pub fn clean(said: &str) -> String {
    let said: String = said.chars().map(|c| if c.is_control() { ' ' } else { c }).collect();
    let said = said.split_whitespace().collect::<Vec<_>>().join(" ");
    if said.chars().any(char::is_alphanumeric) {
        said
    } else {
        String::new()
    }
}

/// How the words end.
#[derive(Clone, Copy, Debug, PartialEq)]
pub enum Ending {
    /// A sentence's end.
    Finished,
    /// Words that lead on, or a comma.
    Leading,
    /// No telling.
    Unknown,
}

pub fn ending(said: &str) -> Ending {
    let Some(last) = said.split_whitespace().last() else {
        return Ending::Unknown;
    };
    let word = last.to_lowercase();
    let word = word.trim_matches(|c| ".,;:!?…\"'”“„()-–—".contains(c));
    let said = said.trim_end();
    if LEADING.contains(&word) || said.ends_with([',', ';', ':', '-', '–', '—', '…']) {
        Ending::Leading
    } else if said.ends_with(['.', '?', '!']) {
        Ending::Finished
    } else {
        Ending::Unknown
    }
}

/// How much of the usual pause to wait before the person counts as done: by
/// Smart Turn's turn, 0 to 1, when it judged, and by how the words end. The
/// voice decides; words that lead on only ever make it wait longer, as the
/// engine puts a full stop on unfinished speech too.
pub fn pause_scale(ends: Ending, turn: Option<f64>) -> f64 {
    match (turn, ends) {
        (None, Ending::Finished) => 0.5,
        (None, Ending::Leading) => 2.0,
        (None, Ending::Unknown) => 1.0,
        (Some(turn), Ending::Finished) if turn >= 0.5 => 0.3,
        (Some(turn), Ending::Leading) if turn >= 0.5 => 1.0,
        (Some(turn), Ending::Unknown) if turn >= 0.5 => 0.5,
        (Some(_), Ending::Finished) => 1.0,
        (Some(_), Ending::Leading) => 2.0,
        (Some(_), Ending::Unknown) => 1.5,
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn how_the_words_end_tells_whether_the_person_is_done() {
        let cases = [
            ("Turn the volume down.", Ending::Finished),
            ("Jaka jest pogoda?", Ending::Finished),
            ("Gdzie on jest?", Ending::Finished),
            ("Wyślę ci adres i", Ending::Leading),
            // A full stop where the engine cut a phrase short is no end.
            ("Wyślę ci adres i.", Ending::Leading),
            ("Open the files and", Ending::Leading),
            ("Spotkajmy się jutro,", Ending::Leading),
            ("Yyy", Ending::Leading),
            ("Open files", Ending::Unknown),
            ("", Ending::Unknown),
        ];
        for (said, ends) in cases {
            assert_eq!(ending(said), ends, "{said}");
        }
    }

    #[test]
    fn the_voice_decides_and_words_that_lead_on_only_add_to_the_wait() {
        use Ending::*;
        let cases = [
            // Without Smart Turn, the words alone.
            (Finished, None, 0.5),
            (Unknown, None, 1.0),
            (Leading, None, 2.0),
            // The voice says done.
            (Finished, Some(0.9), 0.3),
            (Unknown, Some(0.9), 0.5),
            (Leading, Some(0.9), 1.0),
            // The voice says not done, whatever full stop the engine put.
            (Finished, Some(0.1), 1.0),
            (Unknown, Some(0.1), 1.5),
            (Leading, Some(0.1), 2.0),
        ];
        for (ends, turn, scale) in cases {
            assert_eq!(pause_scale(ends, turn), scale, "{ends:?} {turn:?}");
        }
    }

    #[test]
    fn marks_and_noise_with_no_word_are_nothing() {
        assert_eq!(clean(" Tak.\n\u{7}"), "Tak.");
        assert_eq!(clean(". …"), "");
    }
}
