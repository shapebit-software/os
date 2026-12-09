// The web, for the assistant's actions (actions.rs): a page's main text
// (html.rs), and Wikipedia's articles. No page's JavaScript runs: a page that
// needs it says so, and the person's browser can open it.
//
// Only public addresses are reached: a page, or a redirect, to this computer
// or the local network fails, so that no text the model read can make it ask
// the router or a service on this computer for something. The addresses
// checked are the ones connected to.

use std::net::{IpAddr, SocketAddr, ToSocketAddrs};
use std::time::Duration;

use serde_json::Value;

use crate::html::Text;
use crate::http::{self, Request, Target, Url};
use crate::system::{env, fill};
use crate::translations::tr;

// The most text of a page the model gets, in characters: its context holds
// 8192 tokens, with the conversation.
pub const MOST_TEXT: usize = 6000;
const MOST_BYTES: usize = 3_000_000;
const TIMEOUT: Duration = Duration::from_secs(15);
const REDIRECTS: usize = 10;
// Who asks, as Wikipedia's policy wants it told: the OS, not the person.
const AGENT: &str = "ShapeBitOS-Assistant/1.0 (https://shapebit.software)";

/// In tests: this computer's loopback address may be reached, never the
/// local network.
fn local() -> bool {
    env("ASSISTANT_WEB_LOCAL").as_deref() == Some("1")
}

/// Whether an address is on the internet.
fn global(address: IpAddr) -> bool {
    match address {
        IpAddr::V4(v4) => {
            let [a, b, c, _] = v4.octets();
            !(a == 0
                || a == 10
                || a == 127
                || a >= 224
                || a == 100 && (64..128).contains(&b)
                || a == 169 && b == 254
                || a == 172 && (16..32).contains(&b)
                || a == 192 && b == 168
                || a == 192 && b == 0 && (c == 0 || c == 2)
                || a == 198 && (b == 18 || b == 19)
                || a == 198 && b == 51 && c == 100
                || a == 203 && b == 0 && c == 113)
        }
        IpAddr::V6(v6) => {
            if let Some(v4) = v6.to_ipv4_mapped() {
                return global(IpAddr::V4(v4));
            }
            let first = v6.segments()[0];
            !(v6.is_loopback()
                || v6.is_unspecified()
                || first & 0xfe00 == 0xfc00
                || first & 0xffc0 == 0xfe80
                || first & 0xff00 == 0xff00
                || first == 0x2001 && v6.segments()[1] == 0x0db8)
        }
    }
}

/// The address, and where it may be connected to, if the assistant may
/// reach it.
pub fn checked(url: &str) -> Result<(Url, Vec<SocketAddr>), String> {
    let Some(parsed) = Url::parse(url) else {
        return Err(tr("Only web addresses, http or https, can be read."));
    };
    let found: Vec<SocketAddr> = match (parsed.host.as_str(), parsed.port).to_socket_addrs() {
        Ok(found) => found.collect(),
        Err(_) => return Err(fill(&tr("{host} wasn't found."), &[("host", &parsed.host)])),
    };
    let local = local();
    if found.is_empty() || !found.iter().all(|a| global(a.ip()) || local && a.ip().is_loopback()) {
        return Err(fill(
            &tr("{hostname} is on this computer or the local network, which the assistant doesn't reach."),
            &[("hostname", &parsed.host)],
        ));
    }
    Ok((parsed, found))
}

/// Text in a character set: UTF-8, or Latin-1 and its kin, byte by byte.
fn decoded(data: &[u8], charset: &str) -> String {
    match charset.to_ascii_lowercase().as_str() {
        "iso-8859-1" | "latin1" | "latin-1" | "windows-1252" | "cp1252" | "us-ascii" | "ascii" => {
            data.iter().map(|&b| b as char).collect()
        }
        _ => String::from_utf8_lossy(data).into_owned(),
    }
}

/// The charset a page names in its first bytes, as <meta charset=...> does.
fn meta_charset(data: &[u8]) -> Option<String> {
    let head = String::from_utf8_lossy(&data[..data.len().min(4096)]).to_ascii_lowercase();
    let mut rest = head.as_str();
    while let Some(at) = rest.find("<meta") {
        let tag = &rest[at..];
        let tag = &tag[..tag.find('>').unwrap_or(tag.len())];
        if let Some(found) = tag.find("charset=") {
            let value = tag[found + 8..].trim_start_matches(['"', '\'']);
            let name: String = value
                .chars()
                .take_while(|c| c.is_alphanumeric() || *c == '_' || *c == '-')
                .collect();
            if !name.is_empty() {
                return Some(name);
            }
        }
        rest = &rest[at + 5..];
    }
    None
}

/// The final address, the content type, and the text of a page.
pub fn fetch(url: &str, accept: &str) -> Result<(String, String, String), String> {
    let (mut address, mut addresses) = checked(url)?;
    for _ in 0..=REDIRECTS {
        let request = Request::get(Target::Checked(&address, &addresses), TIMEOUT)
            .header("User-Agent", AGENT)
            .header("Accept", accept)
            .header("Accept-Encoding", "identity");
        let mut reply = http::send(request).map_err(|error| format!("The site couldn't be reached: {error}."))?;
        if matches!(reply.status, 301 | 302 | 303 | 307 | 308) {
            if let Some(next) = reply.header("location").and_then(|l| address.join(l)) {
                (address, addresses) = checked(&next.text())?;
                continue;
            }
        }
        if !(200..300).contains(&reply.status) {
            return Err(fill(
                &tr("The site answered {code} {reason}."),
                &[("code", &reply.status.to_string()), ("reason", &reply.reason)],
            ));
        }
        let (kind, charset) = reply.content_type();
        if !kind.starts_with("text/") && kind != "application/xhtml+xml" && kind != "application/json" {
            return Err(fill(
                &tr("That address is a file ({kind}), not a page to read."),
                &[("kind", &kind)],
            ));
        }
        let data = reply
            .read(MOST_BYTES)
            .map_err(|error| format!("The site couldn't be reached: {error}."))?;
        let charset = charset
            .or_else(|| meta_charset(&data))
            .unwrap_or_else(|| "utf-8".into());
        return Ok((address.text(), kind, decoded(&data, &charset)));
    }
    Err(fill(
        &tr("The site answered {code} {reason}."),
        &[("code", "310"), ("reason", "Too many redirects")],
    ))
}

/// The start of a text, up to `most` characters, at a line's end if one is
/// near; it says when it goes on.
pub fn cut(text: &str, most: usize) -> String {
    if text.chars().count() <= most {
        return text.to_string();
    }
    let limit = text.char_indices().nth(most).map_or(text.len(), |(i, _)| i);
    let end = text[..limit]
        .rfind('\n')
        .filter(|&end| text[..end].chars().count() > most / 2)
        .unwrap_or(limit);
    format!(
        "{}\n\n(The page goes on; only its start is here.)",
        text[..end].trim_end()
    )
}

/// What the model reads of a page: its title, address, and main text.
pub fn read_page(url: &str) -> Result<String, String> {
    let (address, kind, body) = fetch(url, "text/html,text/plain;q=0.9")?;
    if kind == "text/plain" {
        return Ok(format!("{address}\n\n{}", cut(body.trim(), MOST_TEXT)));
    }
    let page = Text::read(&body);
    let text = page.text();
    if text.chars().count() < 200 && page.scripts > 0 {
        return Err(tr(
            "This page shows its content with JavaScript, which the assistant doesn't run. The person's browser can open it (open_url).",
        ));
    }
    let title = page.title.split_whitespace().collect::<Vec<_>>().join(" ");
    Ok(if title.is_empty() {
        format!("{address}\n\n{}", cut(&text, MOST_TEXT))
    } else {
        format!("{title}\n{address}\n\n{}", cut(&text, MOST_TEXT))
    })
}

/// The person's language, for Wikipedia's edition, such as "pl".
fn language() -> String {
    let lang = env("LANG").unwrap_or_else(|| "en".into());
    let code = lang
        .split('_')
        .next()
        .unwrap_or("")
        .split('.')
        .next()
        .unwrap_or("")
        .to_lowercase();
    if (2..=3).contains(&code.len()) && code.chars().all(|c| c.is_ascii_lowercase()) && code != "c" {
        code
    } else {
        "en".into()
    }
}

/// The articles that match best, each with its title, address, and start;
/// in the person's language, or else in English.
pub fn search_wikipedia(query: &str) -> Result<String, String> {
    const MOST: usize = 3;
    let wikipedia = env("ASSISTANT_WIKIPEDIA").unwrap_or_else(|| "https://{language}.wikipedia.org".into());
    let mut codes = vec![language()];
    if codes[0] != "en" {
        codes.push("en".into());
    }
    let most = MOST.to_string();
    for code in codes {
        let url = format!(
            "{}/w/api.php?{}",
            fill(&wikipedia, &[("language", &code)]),
            http::encode_query(&[
                ("action", "query"),
                ("format", "json"),
                ("formatversion", "2"),
                ("generator", "search"),
                ("gsrsearch", query),
                ("gsrlimit", &most),
                ("prop", "extracts|info"),
                ("inprop", "url"),
                ("exintro", "1"),
                ("explaintext", "1"),
                ("exlimit", &most),
            ])
        );
        let (_, _, body) = fetch(&url, "application/json")?;
        let answer: Value = serde_json::from_str(&body).map_err(|_| tr("Wikipedia's answer couldn't be read."))?;
        let mut pages = answer
            .pointer("/query/pages")
            .and_then(Value::as_array)
            .cloned()
            .unwrap_or_default();
        if pages.is_empty() {
            continue;
        }
        pages.sort_by_key(|p| p.get("index").and_then(Value::as_i64).unwrap_or(0));
        let field = |page: &Value, name: &str| page.get(name).and_then(Value::as_str).unwrap_or("").to_string();
        return Ok(pages
            .iter()
            .map(|p| {
                format!(
                    "# {}\n{}\n{}",
                    field(p, "title"),
                    field(p, "fullurl"),
                    cut(field(p, "extract").trim(), MOST_TEXT / MOST)
                )
            })
            .collect::<Vec<_>>()
            .join("\n\n"));
    }
    Ok(format!("Wikipedia has no article that matches {query}."))
}

#[cfg(test)]
mod tests {
    use super::*;
    use crate::html::tests::ARTICLE;
    use crate::http::tests::server;
    use crate::system::tests::Environment;

    fn page(status: &str, kind: &str, body: &str, more: &str) -> Vec<u8> {
        format!(
            "HTTP/1.1 {status}\r\nContent-Type: {kind}\r\nContent-Length: {}\r\n{more}\r\n{body}",
            body.len()
        )
        .into_bytes()
    }

    #[test]
    fn a_page_is_its_title_address_and_main_text() {
        let environment = Environment::new();
        environment.set("ASSISTANT_WEB_LOCAL", "1");
        let (url, asked) = server(vec![page("200 OK", "text/html", ARTICLE, "")]);
        let said = read_page(&format!("{url}/otters")).unwrap();
        assert!(
            said.starts_with(&format!("The Otter\n{url}/otters\n\n# Otters\n\nOtters are")),
            "{said}"
        );
        // Header names are written in small letters, as HTTP/2 needs and HTTP/1.1 allows.
        assert!(asked.recv().unwrap().contains("user-agent: ShapeBitOS-Assistant/"));
    }

    #[test]
    fn a_long_page_is_cut_and_says_so() {
        let environment = Environment::new();
        environment.set("ASSISTANT_WEB_LOCAL", "1");
        let (url, _) = server(vec![page(
            "200 OK",
            "text/plain; charset=utf-8",
            &"line of text\n".repeat(2000),
            "",
        )]);
        let said = read_page(&format!("{url}/long")).unwrap();
        assert!(said.len() < MOST_TEXT + 200 && said.ends_with("(The page goes on; only its start is here.)"));
    }

    #[test]
    fn a_page_that_needs_javascript_or_is_a_file_or_gone_says_so() {
        let environment = Environment::new();
        environment.set("ASSISTANT_WEB_LOCAL", "1");
        let app = "<html><body><div id=root></div><script src=app.js></script></body></html>";
        let (url, _) = server(vec![
            page("200 OK", "text/html", app, ""),
            page("200 OK", "application/pdf", "%PDF-1.7", ""),
            page("404 Not Found", "text/html", "<p>no</p>", ""),
        ]);
        for why in ["JavaScript", "a file (application/pdf)", "answered 404 Not Found"] {
            let error = read_page(&format!("{url}/page")).unwrap_err();
            assert!(error.contains(why), "{error}");
        }
    }

    #[test]
    fn only_public_addresses_are_reached_redirects_too() {
        let environment = Environment::new();
        environment.set("ASSISTANT_WEB_LOCAL", "1");
        let (url, _) = server(vec![page(
            "302 Found",
            "text/html",
            "",
            "Location: http://10.0.0.1/admin\r\n",
        )]);
        let error = read_page(&format!("{url}/away")).unwrap_err();
        assert!(
            error.contains("10.0.0.1 is on this computer or the local network"),
            "{error}"
        );
        environment.set("ASSISTANT_WEB_LOCAL", "0");
        for url in [
            "http://127.0.0.1/",
            "http://192.168.1.1/",
            "http://[::1]/",
            "http://169.254.169.254/latest",
        ] {
            assert!(checked(url).unwrap_err().contains("local network"), "{url}");
        }
        assert!(
            checked("file:///etc/passwd")
                .unwrap_err()
                .contains("Only web addresses")
        );
        assert_eq!(checked("https://8.8.8.8/x").unwrap().0.text(), "https://8.8.8.8/x");
    }

    #[test]
    fn wikipedia_is_searched_in_the_persons_language_then_in_english() {
        let environment = Environment::new();
        environment.set("ASSISTANT_WEB_LOCAL", "1");
        environment.set("LANG", "pl_PL.UTF-8");
        let found = r#"{"query": {"pages": [
            {"title": "River otter", "index": 2, "fullurl": "https://en.wikipedia.org/wiki/River_otter", "extract": "Lives in rivers."},
            {"title": "Otter", "index": 1, "fullurl": "https://en.wikipedia.org/wiki/Otter", "extract": "A mammal."}]}}"#;
        let (url, asked) = server(vec![
            page("200 OK", "application/json", r#"{"batchcomplete": true}"#, ""),
            page("200 OK", "application/json", found, ""),
            page("200 OK", "application/json", "{}", ""),
            page("200 OK", "application/json", "{}", ""),
        ]);
        environment.set("ASSISTANT_WIKIPEDIA", format!("{url}/{{language}}"));
        assert_eq!(
            search_wikipedia("otter").unwrap(),
            "# Otter\nhttps://en.wikipedia.org/wiki/Otter\nA mammal.\n\n\
             # River otter\nhttps://en.wikipedia.org/wiki/River_otter\nLives in rivers."
        );
        let paths: Vec<String> = (0..2)
            .map(|_| asked.recv().unwrap().lines().next().unwrap().to_string())
            .collect();
        assert!(paths[0].starts_with("GET /pl/w/api.php?") && paths[1].starts_with("GET /en/w/api.php?"));
        assert!(paths.iter().all(|p| p.contains("gsrsearch=otter")));
        assert_eq!(
            search_wikipedia("zzzz").unwrap(),
            "Wikipedia has no article that matches zzzz."
        );
    }

    #[test]
    fn a_text_is_cut_at_a_line_near_its_end() {
        assert_eq!(cut("short", 10), "short");
        assert_eq!(
            cut("ab\ncdefgh", 6),
            "ab\ncde\n\n(The page goes on; only its start is here.)"
        );
        assert_eq!(
            cut("abcd\nefgh", 6),
            "abcd\n\n(The page goes on; only its start is here.)"
        );
    }
}
