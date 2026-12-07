// A small HTTP/1.1 client, for the models' APIs, the web, and the providers:
// over TCP, with TLS for https, or over a Unix socket, as a local model
// listens. One request for each connection; the answer's body is read as it
// comes, so a stream is read line by line, and a request under way stops at
// once from another thread (Stopper).

use std::io::{self, BufRead, BufReader, Read, Write};
use std::net::{Shutdown, SocketAddr, TcpStream, ToSocketAddrs};
use std::os::unix::net::UnixStream;
use std::path::PathBuf;
use std::sync::Mutex;
use std::sync::atomic::{AtomicBool, Ordering};
use std::time::Duration;

/// An http or https address, in parts.
#[derive(Clone, Debug, PartialEq)]
pub struct Url {
    pub scheme: String,
    /// The host, without brackets around an IPv6 address.
    pub host: String,
    pub port: u16,
    /// The path and the query, from "/".
    pub path: String,
}

impl Url {
    pub fn parse(text: &str) -> Option<Url> {
        let (scheme, rest) = text.trim().split_once("://")?;
        let scheme = scheme.to_ascii_lowercase();
        let default = match scheme.as_str() {
            "http" => 80,
            "https" => 443,
            _ => return None,
        };
        let end = rest.find(['/', '?', '#']).unwrap_or(rest.len());
        let (authority, path) = rest.split_at(end);
        let authority = authority.rsplit_once('@').map_or(authority, |(_, a)| a);
        let (host, port) = if let Some(inner) = authority.strip_prefix('[') {
            let (host, after) = inner.split_once(']')?;
            (host, after.strip_prefix(':'))
        } else {
            match authority.rsplit_once(':') {
                Some((host, port)) => (host, Some(port)),
                None => (authority, None),
            }
        };
        let port = match port {
            Some("") | None => default,
            Some(port) => port.parse().ok()?,
        };
        if host.is_empty() {
            return None;
        }
        let path = path.split('#').next().unwrap_or("");
        let path = if path.starts_with('/') {
            path.to_string()
        } else {
            format!("/{path}")
        };
        Some(Url {
            scheme,
            host: host.to_ascii_lowercase(),
            port,
            path,
        })
    }

    fn authority(&self) -> String {
        let host = if self.host.contains(':') {
            format!("[{}]", self.host)
        } else {
            self.host.clone()
        };
        let default = if self.scheme == "https" { 443 } else { 80 };
        if self.port == default {
            host
        } else {
            format!("{host}:{}", self.port)
        }
    }

    /// The address written whole.
    pub fn text(&self) -> String {
        format!("{}://{}{}", self.scheme, self.authority(), self.path)
    }

    /// Another address, as a page's link or a redirect gives it, from this one.
    pub fn join(&self, other: &str) -> Option<Url> {
        if other.contains("://") {
            return Url::parse(other);
        }
        if let Some(rest) = other.strip_prefix("//") {
            return Url::parse(&format!("{}://{rest}", self.scheme));
        }
        let path = if other.starts_with('/') {
            other.to_string()
        } else {
            let base = self.path.split('?').next().unwrap_or("/");
            format!("{}{other}", &base[..=base.rfind('/').unwrap_or(0)])
        };
        Url::parse(&format!("{}://{}{path}", self.scheme, self.authority()))
    }
}

/// A form's or a query's fields, decoded.
pub fn parse_query(query: &str) -> Vec<(String, String)> {
    query
        .split('&')
        .filter(|field| !field.is_empty())
        .map(|field| {
            let (name, value) = field.split_once('=').unwrap_or((field, ""));
            (decode(name), decode(value))
        })
        .collect()
}

fn decode(text: &str) -> String {
    let bytes = text.as_bytes();
    let mut out = Vec::with_capacity(bytes.len());
    let mut i = 0;
    while i < bytes.len() {
        match bytes[i] {
            b'+' => out.push(b' '),
            b'%' if i + 2 < bytes.len() => {
                let hex = |b: u8| (b as char).to_digit(16);
                match (hex(bytes[i + 1]), hex(bytes[i + 2])) {
                    (Some(high), Some(low)) => {
                        out.push((high * 16 + low) as u8);
                        i += 2;
                    }
                    _ => out.push(b'%'),
                }
            }
            byte => out.push(byte),
        }
        i += 1;
    }
    String::from_utf8_lossy(&out).into_owned()
}

/// Fields as a query or a form: letters, digits, and "_.-~" as they are,
/// spaces as "+", the rest as %XX.
pub fn encode_query(fields: &[(&str, &str)]) -> String {
    let encode = |text: &str| -> String {
        text.bytes()
            .map(|b| match b {
                b'A'..=b'Z' | b'a'..=b'z' | b'0'..=b'9' | b'_' | b'.' | b'-' | b'~' => (b as char).to_string(),
                b' ' => "+".to_string(),
                _ => format!("%{b:02X}"),
            })
            .collect()
    };
    fields
        .iter()
        .map(|(name, value)| format!("{}={}", encode(name), encode(value)))
        .collect::<Vec<_>>()
        .join("&")
}

/// Where a request goes.
pub enum Target<'a> {
    Url(&'a Url),
    /// An address, connected to at these addresses alone, as checked.
    Checked(&'a Url, &'a [SocketAddr]),
    /// A Unix socket, with the path asked for.
    Unix(PathBuf, &'a str),
}

trait Stream: Read + Write + Send {}
impl<T: Read + Write + Send> Stream for T {}

/// What stops a request under way, from another thread: once stopped, its
/// connection, and any it makes later, ends at once.
#[derive(Default)]
pub struct Stopper {
    stopped: AtomicBool,
    socket: Mutex<Option<Socket>>,
}

enum Socket {
    Tcp(TcpStream),
    Unix(UnixStream),
}

impl Socket {
    fn shutdown(&self) {
        let _ = match self {
            Socket::Tcp(s) => s.shutdown(Shutdown::Both),
            Socket::Unix(s) => s.shutdown(Shutdown::Both),
        };
    }
}

impl Stopper {
    pub fn stop(&self) {
        self.stopped.store(true, Ordering::SeqCst);
        if let Some(socket) = self.socket.lock().unwrap().as_ref() {
            socket.shutdown();
        }
    }

    pub fn stopped(&self) -> bool {
        self.stopped.load(Ordering::SeqCst)
    }

    fn hold(&self, socket: Socket) {
        let mut held = self.socket.lock().unwrap();
        if self.stopped() {
            socket.shutdown();
        }
        *held = Some(socket);
    }
}

pub struct Request<'a> {
    pub method: &'a str,
    pub target: Target<'a>,
    pub headers: Vec<(&'a str, String)>,
    pub body: &'a [u8],
    pub timeout: Duration,
    pub stopper: Option<&'a Stopper>,
}

impl<'a> Request<'a> {
    pub fn get(target: Target<'a>, timeout: Duration) -> Self {
        Request {
            method: "GET",
            target,
            headers: Vec::new(),
            body: b"",
            timeout,
            stopper: None,
        }
    }

    pub fn post(target: Target<'a>, body: &'a [u8], timeout: Duration) -> Self {
        Request {
            method: "POST",
            target,
            headers: Vec::new(),
            body,
            timeout,
            stopper: None,
        }
    }

    pub fn header(mut self, name: &'a str, value: impl Into<String>) -> Self {
        self.headers.push((name, value.into()));
        self
    }
}

pub struct Response {
    pub status: u16,
    pub reason: String,
    headers: Vec<(String, String)>,
    body: BufReader<Body>,
}

impl Response {
    pub fn header(&self, name: &str) -> Option<&str> {
        self.headers
            .iter()
            .find(|(n, _)| n.eq_ignore_ascii_case(name))
            .map(|(_, v)| v.as_str())
    }

    /// The content type, as "type/subtype", in small letters; and its charset.
    pub fn content_type(&self) -> (String, Option<String>) {
        let value = self.header("content-type").unwrap_or("text/plain");
        let mut parts = value.split(';');
        let kind = parts.next().unwrap_or("").trim().to_ascii_lowercase();
        let charset = parts
            .filter_map(|p| p.trim().split_once('='))
            .find(|(k, _)| k.trim().eq_ignore_ascii_case("charset"))
            .map(|(_, v)| v.trim().trim_matches('"').to_string());
        (if kind.is_empty() { "text/plain".into() } else { kind }, charset)
    }

    /// The next line of the body, with its end, or None at its end.
    pub fn read_line(&mut self) -> io::Result<Option<Vec<u8>>> {
        let mut line = Vec::new();
        Ok((self.body.read_until(b'\n', &mut line)? > 0).then_some(line))
    }

    /// The body, up to `most` bytes.
    pub fn read(&mut self, most: usize) -> io::Result<Vec<u8>> {
        let mut data = Vec::new();
        (&mut self.body).take(most as u64).read_to_end(&mut data)?;
        Ok(data)
    }
}

/// A body: as long as its Content-Length says, in chunks, or to the end.
struct Body {
    stream: BufReader<Box<dyn Stream>>,
    mode: Mode,
}

enum Mode {
    Length(u64),
    Chunked(u64),
    Ended,
    Rest,
}

impl Read for Body {
    fn read(&mut self, buffer: &mut [u8]) -> io::Result<usize> {
        loop {
            match self.mode {
                Mode::Ended => return Ok(0),
                Mode::Rest => return self.stream.read(buffer),
                Mode::Length(0) => self.mode = Mode::Ended,
                Mode::Length(left) => {
                    let most = buffer.len().min(left as usize);
                    let read = self.stream.read(&mut buffer[..most])?;
                    if read == 0 {
                        return Err(io::ErrorKind::UnexpectedEof.into());
                    }
                    self.mode = Mode::Length(left - read as u64);
                    return Ok(read);
                }
                Mode::Chunked(0) => {
                    let mut line = String::new();
                    self.stream.read_line(&mut line)?;
                    if line.trim().is_empty() {
                        // The end of a chunk, before the next one's size.
                        line.clear();
                        if self.stream.read_line(&mut line)? == 0 {
                            return Err(io::ErrorKind::UnexpectedEof.into());
                        }
                    }
                    let size = line.trim().split(';').next().unwrap_or("");
                    let size = u64::from_str_radix(size.trim(), 16).map_err(|_| io::ErrorKind::InvalidData)?;
                    self.mode = if size == 0 { Mode::Ended } else { Mode::Chunked(size) };
                }
                Mode::Chunked(left) => {
                    let most = buffer.len().min(left as usize);
                    let read = self.stream.read(&mut buffer[..most])?;
                    if read == 0 {
                        return Err(io::ErrorKind::UnexpectedEof.into());
                    }
                    self.mode = Mode::Chunked(left - read as u64);
                    return Ok(read);
                }
            }
        }
    }
}

fn connect(url: &Url, addresses: Option<&[SocketAddr]>, timeout: Duration) -> io::Result<TcpStream> {
    let found: Vec<SocketAddr> = match addresses {
        Some(addresses) => addresses.to_vec(),
        None => (url.host.as_str(), url.port).to_socket_addrs()?.collect(),
    };
    let mut last = io::Error::new(io::ErrorKind::NotFound, "no address");
    for address in found {
        let address = SocketAddr::new(address.ip(), url.port);
        match TcpStream::connect_timeout(&address, timeout) {
            Ok(stream) => return Ok(stream),
            Err(error) => last = error,
        }
    }
    Err(last)
}

/// Sends the request, and reads the answer's status and headers.
pub fn send(request: Request) -> io::Result<Response> {
    let timeout = Some(request.timeout);
    let (mut stream, host, path): (Box<dyn Stream>, String, String) = match &request.target {
        Target::Unix(socket, path) => {
            let stream = UnixStream::connect(socket)?;
            stream.set_read_timeout(timeout)?;
            stream.set_write_timeout(timeout)?;
            if let Some(stopper) = request.stopper {
                stopper.hold(Socket::Unix(stream.try_clone()?));
            }
            (Box::new(stream), "localhost".into(), path.to_string())
        }
        Target::Url(url) | Target::Checked(url, _) => {
            let addresses = match &request.target {
                Target::Checked(_, addresses) => Some(*addresses),
                _ => None,
            };
            let stream = connect(url, addresses, request.timeout)?;
            stream.set_read_timeout(timeout)?;
            stream.set_write_timeout(timeout)?;
            if let Some(stopper) = request.stopper {
                stopper.hold(Socket::Tcp(stream.try_clone()?));
            }
            let stream: Box<dyn Stream> = if url.scheme == "https" {
                let connector = native_tls::TlsConnector::new().map_err(io::Error::other)?;
                Box::new(
                    connector
                        .connect(&url.host, stream)
                        .map_err(|e| io::Error::other(e.to_string()))?,
                )
            } else {
                Box::new(stream)
            };
            (stream, url.authority(), url.path.clone())
        }
    };
    let mut head = format!(
        "{} {path} HTTP/1.1\r\nHost: {host}\r\nConnection: close\r\n",
        request.method
    );
    for (name, value) in &request.headers {
        head.push_str(&format!("{name}: {value}\r\n"));
    }
    if request.method != "GET" || !request.body.is_empty() {
        head.push_str(&format!("Content-Length: {}\r\n", request.body.len()));
    }
    head.push_str("\r\n");
    let mut message = head.into_bytes();
    message.extend_from_slice(request.body);
    stream.write_all(&message)?;
    stream.flush()?;

    let mut reader = BufReader::new(stream);
    let mut line = String::new();
    // An interim answer, such as 100 Continue, is followed by the answer.
    let (status, reason) = loop {
        line.clear();
        if reader.read_line(&mut line)? == 0 {
            return Err(io::ErrorKind::UnexpectedEof.into());
        }
        let mut parts = line.trim_end().splitn(3, ' ');
        let version = parts.next().unwrap_or("");
        if !version.starts_with("HTTP/") {
            return Err(io::Error::new(io::ErrorKind::InvalidData, "not HTTP"));
        }
        let status: u16 = parts
            .next()
            .and_then(|s| s.parse().ok())
            .ok_or(io::ErrorKind::InvalidData)?;
        let reason = parts.next().unwrap_or("").to_string();
        if (100..200).contains(&status) {
            loop {
                line.clear();
                if reader.read_line(&mut line)? == 0 || line.trim().is_empty() {
                    break;
                }
            }
            continue;
        }
        break (status, reason);
    };
    let mut headers = Vec::new();
    loop {
        line.clear();
        if reader.read_line(&mut line)? == 0 || line.trim().is_empty() {
            break;
        }
        if let Some((name, value)) = line.split_once(':') {
            headers.push((name.trim().to_string(), value.trim().to_string()));
        }
    }
    let find = |name: &str| {
        headers
            .iter()
            .find(|(n, _)| n.eq_ignore_ascii_case(name))
            .map(|(_, v)| v.as_str())
    };
    let mode = if request.method == "HEAD" || status == 204 || status == 304 {
        Mode::Ended
    } else if find("transfer-encoding").is_some_and(|v| v.to_ascii_lowercase().contains("chunked")) {
        Mode::Chunked(0)
    } else if let Some(length) = find("content-length").and_then(|v| v.parse().ok()) {
        Mode::Length(length)
    } else {
        Mode::Rest
    };
    Ok(Response {
        status,
        reason,
        headers,
        body: BufReader::new(Body { stream: reader, mode }),
    })
}

#[cfg(test)]
pub mod tests {
    use super::*;
    use std::net::TcpListener;

    /// A server on this computer that answers each connection with the next
    /// of `answers`, written as they are; it hands back what it was asked.
    pub fn server(answers: Vec<Vec<u8>>) -> (String, std::sync::mpsc::Receiver<String>) {
        let listener = TcpListener::bind("127.0.0.1:0").unwrap();
        let url = format!("http://127.0.0.1:{}", listener.local_addr().unwrap().port());
        let (asked, heard) = std::sync::mpsc::channel();
        std::thread::spawn(move || {
            for answer in answers {
                let Ok((mut stream, _)) = listener.accept() else { return };
                let mut reader = BufReader::new(stream.try_clone().unwrap());
                let mut request = String::new();
                let mut length = 0;
                loop {
                    let mut line = String::new();
                    if reader.read_line(&mut line).unwrap_or(0) == 0 || line.trim().is_empty() {
                        break;
                    }
                    if let Some(v) = line.to_ascii_lowercase().strip_prefix("content-length:") {
                        length = v.trim().parse().unwrap_or(0);
                    }
                    request.push_str(&line);
                }
                let mut body = vec![0; length];
                let _ = reader.read_exact(&mut body);
                request.push_str(&String::from_utf8_lossy(&body));
                let _ = asked.send(request);
                let _ = stream.write_all(&answer);
            }
        });
        (url, heard)
    }

    #[test]
    fn addresses_are_parsed_and_joined() {
        let url = Url::parse("HTTPS://Example.org:8443/a/b?q=1#top").unwrap();
        assert_eq!(
            (url.host.as_str(), url.port, url.path.as_str()),
            ("example.org", 8443, "/a/b?q=1")
        );
        assert_eq!(url.join("c").unwrap().text(), "https://example.org:8443/a/c");
        assert_eq!(url.join("/d").unwrap().text(), "https://example.org:8443/d");
        assert_eq!(url.join("http://other.org").unwrap().text(), "http://other.org/");
        assert_eq!(Url::parse("http://[::1]:80/").unwrap().host, "::1");
        assert!(Url::parse("file:///etc/passwd").is_none());
        assert!(Url::parse("https:///x").is_none());
    }

    #[test]
    fn queries_are_written_and_read_as_forms_are() {
        let text = encode_query(&[("q", "a b&c"), ("r", "ż")]);
        assert_eq!(text, "q=a+b%26c&r=%C5%BC");
        assert_eq!(
            parse_query(&text),
            [("q".into(), "a b&c".into()), ("r".into(), "ż".into())]
        );
    }

    #[test]
    fn a_body_is_read_by_its_length_in_chunks_or_to_its_end() {
        let (url, _) = server(vec![
            b"HTTP/1.1 200 OK\r\nContent-Length: 5\r\n\r\nhello and more".to_vec(),
            b"HTTP/1.1 200 OK\r\nTransfer-Encoding: chunked\r\n\r\n4\r\ndata\r\n6\r\n: one\n\r\n0\r\n\r\n".to_vec(),
            b"HTTP/1.0 404 Not Found\r\nContent-Type: text/html; charset=ISO-8859-2\r\n\r\ngone".to_vec(),
        ]);
        let url = Url::parse(&url).unwrap();
        let timeout = Duration::from_secs(5);
        assert_eq!(
            send(Request::get(Target::Url(&url), timeout))
                .unwrap()
                .read(100)
                .unwrap(),
            b"hello"
        );
        let mut chunked = send(Request::get(Target::Url(&url), timeout)).unwrap();
        assert_eq!(chunked.read_line().unwrap().unwrap(), b"data: one\n");
        assert_eq!(chunked.read_line().unwrap(), None);
        let mut gone = send(Request::get(Target::Url(&url), timeout)).unwrap();
        assert_eq!((gone.status, gone.reason.as_str()), (404, "Not Found"));
        assert_eq!(gone.content_type(), ("text/html".into(), Some("ISO-8859-2".into())));
        assert_eq!(gone.read(100).unwrap(), b"gone");
    }
}
