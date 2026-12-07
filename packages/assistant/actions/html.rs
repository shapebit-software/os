// A page's title and readable text (web.rs): headings, paragraphs, and
// lists, without scripts, menus, and forms; the main or article part's alone,
// if the page marks one. A list that is nearly all links, such as a menu or
// the page's other languages, is left out.
//
// The page is read as browsers' tolerant parsers read it, tag by tag, as
// Python's html.parser does: script and style hold raw text, and a tag closed
// in itself ("<br/>") opens and closes.

const SKIPPED: [&str; 12] = [
    "script", "style", "noscript", "template", "svg", "nav", "header", "footer", "aside", "form", "button", "select",
];
const VOID: [&str; 13] = [
    "area", "base", "br", "col", "embed", "hr", "img", "input", "link", "meta", "source", "track", "wbr",
];
const BLOCKS: [&str; 13] = [
    "p",
    "div",
    "section",
    "tr",
    "table",
    "ul",
    "ol",
    "dl",
    "blockquote",
    "pre",
    "figure",
    "dd",
    "dt",
];
const MAIN: [&str; 2] = ["main", "article"];

enum Token {
    Start(String, Vec<(String, Option<String>)>, bool),
    End(String),
    Data(String),
}

/// The page's tokens, in order.
fn tokens(page: &str) -> Vec<Token> {
    let mut found = Vec::new();
    let mut rest = page;
    let mut text = String::new();
    let flush = |text: &mut String, found: &mut Vec<Token>| {
        if !text.is_empty() {
            found.push(Token::Data(html_escape::decode_html_entities(text).into_owned()));
            text.clear();
        }
    };
    while !rest.is_empty() {
        let Some(at) = rest.find('<') else {
            text.push_str(rest);
            break;
        };
        text.push_str(&rest[..at]);
        rest = &rest[at..];
        let next = rest[1..].chars().next();
        if rest.starts_with("<!--") {
            flush(&mut text, &mut found);
            rest = rest[4..].find("-->").map_or("", |end| &rest[4 + end + 3..]);
        } else if rest.starts_with("<!") || rest.starts_with("<?") {
            flush(&mut text, &mut found);
            rest = rest.find('>').map_or("", |end| &rest[end + 1..]);
        } else if rest.starts_with("</") && rest[2..].starts_with(|c: char| c.is_ascii_alphabetic()) {
            flush(&mut text, &mut found);
            let end = rest.find('>').unwrap_or(rest.len());
            let name: String = rest[2..end]
                .chars()
                .take_while(|c| !c.is_whitespace() && *c != '/')
                .collect::<String>()
                .to_ascii_lowercase();
            found.push(Token::End(name));
            rest = rest.get(end + 1..).unwrap_or("");
        } else if next.is_some_and(|c| c.is_ascii_alphabetic()) {
            flush(&mut text, &mut found);
            let (token, after) = start_tag(&rest[1..]);
            rest = after;
            if let Token::Start(name, _, false) = &token {
                if name == "script" || name == "style" {
                    let close = format!("</{name}");
                    let end = rest.to_ascii_lowercase().find(&close).unwrap_or(rest.len());
                    let raw = rest[..end].to_string();
                    let name = name.clone();
                    found.push(token);
                    if !raw.is_empty() {
                        found.push(Token::Data(raw));
                    }
                    found.push(Token::End(name));
                    rest = rest[end..].find('>').map_or("", |e| &rest[end + e + 1..]);
                    continue;
                }
            }
            found.push(token);
        } else {
            text.push('<');
            rest = &rest[1..];
        }
    }
    flush(&mut text, &mut found);
    found
}

/// A start tag, from after its "<": the token, and what follows it.
fn start_tag(text: &str) -> (Token, &str) {
    let mut chars = text.char_indices().peekable();
    let mut name = String::new();
    while let Some(&(_, c)) = chars.peek() {
        if c.is_whitespace() || c == '>' || c == '/' {
            break;
        }
        name.push(c.to_ascii_lowercase());
        chars.next();
    }
    let mut attributes = Vec::new();
    let mut closed = false;
    loop {
        while chars.peek().is_some_and(|&(_, c)| c.is_whitespace()) {
            chars.next();
        }
        match chars.next() {
            None => return (Token::Start(name, attributes, closed), ""),
            Some((i, '>')) => return (Token::Start(name, attributes, closed), &text[i + 1..]),
            Some((_, '/')) => closed = chars.peek().is_some_and(|&(_, c)| c == '>'),
            Some((_, first)) => {
                let mut key = first.to_ascii_lowercase().to_string();
                while let Some(&(_, c)) = chars.peek() {
                    if c.is_whitespace() || c == '=' || c == '>' || c == '/' {
                        break;
                    }
                    key.push(c.to_ascii_lowercase());
                    chars.next();
                }
                while chars.peek().is_some_and(|&(_, c)| c.is_whitespace()) {
                    chars.next();
                }
                let mut value = None;
                if chars.peek().is_some_and(|&(_, c)| c == '=') {
                    chars.next();
                    while chars.peek().is_some_and(|&(_, c)| c.is_whitespace()) {
                        chars.next();
                    }
                    let mut said = String::new();
                    match chars.peek().map(|&(_, c)| c) {
                        Some(quote @ ('"' | '\'')) => {
                            chars.next();
                            for (_, c) in chars.by_ref() {
                                if c == quote {
                                    break;
                                }
                                said.push(c);
                            }
                        }
                        _ => {
                            while let Some(&(_, c)) = chars.peek() {
                                if c.is_whitespace() || c == '>' {
                                    break;
                                }
                                said.push(c);
                                chars.next();
                            }
                        }
                    }
                    value = Some(html_escape::decode_html_entities(&said).into_owned());
                }
                attributes.push((key, value));
            }
        }
    }
}

fn heading(tag: &str) -> Option<usize> {
    let level = tag.strip_prefix('h')?.parse().ok()?;
    (1..=6).contains(&level).then_some(level)
}

#[derive(Default)]
pub struct Text {
    pub title: String,
    in_title: bool,
    skipping: Vec<String>,
    main_depth: usize,
    all: Vec<String>,
    main: Vec<String>,
    pub scripts: usize,
    // The lists open: where their text starts in all and main, their
    // characters, and those in links; and how deep in links this is.
    lists: Vec<[usize; 4]>,
    in_link: usize,
}

impl Text {
    pub fn read(page: &str) -> Text {
        let mut text = Text::default();
        for token in tokens(page) {
            match token {
                Token::Start(tag, attributes, closed) => {
                    text.start(&tag, &attributes);
                    if closed {
                        text.end(&tag);
                    }
                }
                Token::End(tag) => text.end(&tag),
                Token::Data(data) => text.data(&data),
            }
        }
        text
    }

    fn start(&mut self, tag: &str, attributes: &[(String, Option<String>)]) {
        if tag == "script" {
            self.scripts += 1;
        }
        if VOID.contains(&tag) {
            if tag == "br" && self.skipping.is_empty() {
                self.add("\n");
            }
            return;
        }
        let attribute = |name: &str| attributes.iter().find(|(k, _)| k == name).map(|(_, v)| v.as_deref());
        if !self.skipping.is_empty()
            || SKIPPED.contains(&tag) && !(tag == "header" && self.main_depth > 0)
            || attribute("hidden").is_some()
            || attribute("aria-hidden") == Some(Some("true"))
        {
            self.skipping.push(tag.to_string());
            return;
        }
        if tag == "title" {
            self.in_title = true;
        }
        if tag == "a" {
            self.in_link += 1;
        }
        if tag == "ul" || tag == "ol" {
            self.lists.push([self.all.len(), self.main.len(), 0, 0]);
        }
        if MAIN.contains(&tag) {
            self.main_depth += 1;
        }
        if let Some(level) = heading(tag) {
            self.add(&format!("\n\n{} ", "#".repeat(level)));
        } else if tag == "li" {
            self.add("\n- ");
        } else if BLOCKS.contains(&tag) {
            self.add("\n");
        }
    }

    fn end(&mut self, tag: &str) {
        if !self.skipping.is_empty() {
            // Pages leave tags open, such as p: what was opened since closes too.
            if let Some(at) = self.skipping.iter().rposition(|t| t == tag) {
                self.skipping.truncate(at);
            }
            return;
        }
        if tag == "title" {
            self.in_title = false;
        }
        if tag == "a" && self.in_link > 0 {
            self.in_link -= 1;
        }
        if (tag == "ul" || tag == "ol") && !self.lists.is_empty() {
            let [all_at, main_at, chars, linked] = self.lists.pop().unwrap();
            if chars > 0 && linked as f64 / chars as f64 > 0.8 {
                self.all.truncate(all_at);
                self.main.truncate(main_at);
                return;
            }
        }
        if MAIN.contains(&tag) && self.main_depth > 0 {
            self.main_depth -= 1;
        }
        if heading(tag).is_some() || BLOCKS.contains(&tag) {
            self.add("\n");
        }
    }

    fn data(&mut self, data: &str) {
        if self.in_title {
            self.title.push_str(data);
        } else if self.skipping.is_empty() {
            let count = data.trim().chars().count();
            for held in &mut self.lists {
                held[2] += count;
                if self.in_link > 0 {
                    held[3] += count;
                }
            }
            self.add(data);
        }
    }

    fn add(&mut self, text: &str) {
        self.all.push(text.to_string());
        if self.main_depth > 0 {
            self.main.push(text.to_string());
        }
    }

    /// The text: the main part's, if it has enough, or else all of it.
    pub fn text(&self) -> String {
        let tidy = |pieces: &[String]| {
            let joined = pieces.concat();
            let lines: Vec<String> = joined
                .split('\n')
                .map(|line| line.split_whitespace().collect::<Vec<_>>().join(" "))
                .collect();
            let mut text = lines.join("\n");
            while text.contains("\n\n\n") {
                text = text.replace("\n\n\n", "\n\n");
            }
            text.trim().to_string()
        };
        let main = tidy(&self.main);
        if main.chars().count() >= 200 {
            main
        } else {
            tidy(&self.all)
        }
    }
}

#[cfg(test)]
pub mod tests {
    use super::*;

    pub const ARTICLE: &str = concat!(
        "<!doctype html><html><head><meta charset=\"utf-8\"><title> The  Otter </title>\n",
        "<script>track('<p>')</script><style>p { color: red }</style></head><body>\n",
        "<nav><a href=\"/\">Home</a> <a href=\"/news\">News</a></nav>\n",
        "<div hidden><p>Hidden offer</div>\n",
        "<main><article><header><h1>Otters</h1></header>\n",
        "<ul class=\"languages\"><li><a href=\"/de\">Deutsch</a><li><a href=\"/pl\">Polski</a></ul>\n",
        "<p>Otters are <b>semi-aquatic</b> mammals &amp; swim.<br>They eat fish.</p>\n",
        "<ul><li>Sea otter<li>River otter</ul>\n<!-- a comment -->\n<p>",
        "They hold hands while sleeping. They hold hands while sleeping. They hold hands while sleeping. ",
        "They hold hands while sleeping. They hold hands while sleeping. They hold hands while sleeping. ",
        "They hold hands while sleeping. They hold hands while sleeping. </p></article></main>\n",
        "<aside>Ad: buy now</aside><footer>© Zoo</footer></body></html>"
    );

    #[test]
    fn a_page_is_its_title_and_main_text() {
        let page = Text::read(ARTICLE);
        assert_eq!(page.title.split_whitespace().collect::<Vec<_>>().join(" "), "The Otter");
        let text = page.text();
        assert!(
            text.starts_with("# Otters\n\nOtters are semi-aquatic mammals & swim.\nThey eat fish."),
            "{text}"
        );
        assert!(text.contains("- Sea otter\n- River otter"));
        for left_out in [
            "Home",
            "track",
            "color",
            "Hidden offer",
            "Deutsch",
            "Ad:",
            "Zoo",
            "comment",
        ] {
            assert!(!text.contains(left_out), "{left_out}");
        }
        assert_eq!(page.scripts, 1);
    }

    #[test]
    fn without_a_main_part_the_whole_page_is_read() {
        let page = Text::read("<body><div/>Plain <i>text</i>,<br/>two lines<span hidden/>.</body>");
        assert_eq!(page.text(), "Plain text,\ntwo lines.");
    }
}
