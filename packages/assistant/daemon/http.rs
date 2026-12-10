// HTTP, with ureq, for the models' APIs, the web, and the providers: over
// TCP, with TLS for https (native-tls, the system's certificates), or over a
// Unix socket, as a local model listens. One request for each connection; the
// answer's body is read as it comes, so a stream is read line by line, and a
// request under way stops at once from another thread (Stopper).
//
// The Unix socket's connector and the checked addresses' resolver use ureq's
// unversioned API, which a new ureq may change: its tests here say so.

use std::fmt;
use std::io::{self, BufRead, BufReader, Read, Write};
use std::net::{Shutdown, SocketAddr};
use std::os::unix::net::UnixStream;
use std::path::PathBuf;
use std::sync::atomic::{AtomicBool, Ordering};
use std::sync::{Arc, Mutex};
use std::time::Duration;

use ureq::config::{AutoHeaderValue, Config};
use ureq::http::{self as protocol, Uri};
use ureq::tls::{RootCerts, TlsConfig, TlsProvider};
use ureq::unversioned::resolver::{DefaultResolver, ResolvedSocketAddrs, Resolver};
use ureq::unversioned::transport::{
    Buffers, ConnectionDetails, Connector, DefaultConnector, LazyBuffers, NextTimeout, ShutdownHandle, Transport,
};
use ureq::{Agent, BodyReader};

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

/// What stops a request under way, from another thread: once stopped, its
/// connection, and any it makes later, ends at once.
#[derive(Default)]
pub struct Stopper {
    stopped: AtomicBool,
    agent: Mutex<Option<Agent>>,
}

impl Stopper {
    pub fn stop(&self) {
        self.stopped.store(true, Ordering::SeqCst);
        if let Some(agent) = self.agent.lock().unwrap().take() {
            agent.shutdown();
        }
    }

    pub fn stopped(&self) -> bool {
        self.stopped.load(Ordering::SeqCst)
    }

    fn hold(&self, agent: &Agent) {
        let mut held = self.agent.lock().unwrap();
        if self.stopped() {
            agent.clone().shutdown();
        } else {
            *held = Some(agent.clone());
        }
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
    headers: protocol::HeaderMap,
    body: BufReader<BodyReader<'static>>,
}

impl Response {
    pub fn header(&self, name: &str) -> Option<&str> {
        self.headers.get(name).and_then(|value| value.to_str().ok())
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

/// Connects to a Unix socket, whatever the address's host.
#[derive(Debug)]
struct Unix(PathBuf);

struct UnixTransport {
    stream: UnixStream,
    buffers: LazyBuffers,
    // Kept for as long as the connection: the agent holds it weakly.
    _closer: Arc<dyn ShutdownHandle>,
}

/// Ends the connection when its agent shuts down.
struct Closer(UnixStream);

impl ShutdownHandle for Closer {
    fn shutdown(&self) {
        let _ = self.0.shutdown(Shutdown::Both);
    }
}

impl fmt::Debug for UnixTransport {
    fn fmt(&self, f: &mut fmt::Formatter<'_>) -> fmt::Result {
        f.write_str("UnixTransport")
    }
}

impl Connector for Unix {
    type Out = UnixTransport;

    fn connect(&self, details: &ConnectionDetails, _: Option<()>) -> Result<Option<UnixTransport>, ureq::Error> {
        let stream = UnixStream::connect(&self.0)?;
        let closer: Arc<dyn ShutdownHandle> = Arc::new(Closer(stream.try_clone()?));
        (details.register_shutdown)(Arc::downgrade(&closer))?;
        let config = details.config;
        let buffers = LazyBuffers::new(config.input_buffer_size(), config.output_buffer_size());
        Ok(Some(UnixTransport {
            stream,
            buffers,
            _closer: closer,
        }))
    }
}

impl Transport for UnixTransport {
    fn buffers(&mut self) -> &mut dyn Buffers {
        &mut self.buffers
    }

    fn transmit_output(&mut self, amount: usize, timeout: NextTimeout) -> Result<(), ureq::Error> {
        self.stream.set_write_timeout(timeout.not_zero().map(|t| *t))?;
        self.stream.write_all(&self.buffers.output()[..amount])?;
        Ok(())
    }

    fn await_input(&mut self, timeout: NextTimeout) -> Result<bool, ureq::Error> {
        self.stream.set_read_timeout(timeout.not_zero().map(|t| *t))?;
        let read = self.stream.read(self.buffers.input_append_buf())?;
        self.buffers.input_appended(read);
        Ok(read > 0)
    }

    fn is_open(&mut self) -> bool {
        true
    }
}

/// Connects only to these addresses, as checked before, never to what the
/// host's name resolves to now.
#[derive(Debug)]
struct Checked(Vec<SocketAddr>);

impl Resolver for Checked {
    fn resolve(&self, uri: &Uri, _: &Config, _: NextTimeout) -> Result<ResolvedSocketAddrs, ureq::Error> {
        let https = uri.scheme_str() == Some("https");
        let port = uri.port_u16().unwrap_or(if https { 443 } else { 80 });
        let mut addresses = self.empty();
        // ureq keeps 16 addresses at most.
        for address in self.0.iter().take(16) {
            addresses.push(SocketAddr::new(address.ip(), port));
        }
        if addresses.is_empty() {
            return Err(ureq::Error::HostNotFound);
        }
        Ok(addresses)
    }
}

/// An agent for one request: no proxy, redirect, or user agent of its own;
/// a status is an answer, not an error; and the timeout bounds the connect
/// and each read and write, as a stream may go on for long.
fn agent(target: &Target, timeout: Duration) -> Agent {
    let tls = TlsConfig::builder()
        .provider(TlsProvider::NativeTls)
        .root_certs(RootCerts::PlatformVerifier)
        .build();
    let config = Agent::config_builder()
        .proxy(None)
        .max_redirects(0)
        .http_status_as_error(false)
        .user_agent(AutoHeaderValue::None)
        .timeout_connect(Some(timeout))
        .timeout_per_read(Some(timeout))
        .timeout_per_write(Some(timeout))
        .tls_config(tls)
        .build();
    match target {
        Target::Url(_) => Agent::new_with_config(config),
        Target::Checked(_, addresses) => {
            Agent::with_parts(config, DefaultConnector::new(), Checked(addresses.to_vec()))
        }
        Target::Unix(socket, _) => Agent::with_parts(config, Unix(socket.clone()), DefaultResolver::default()),
    }
}

/// Sends the request, and reads the answer's status and headers.
pub fn send(request: Request) -> io::Result<Response> {
    let agent = agent(&request.target, request.timeout);
    if let Some(stopper) = request.stopper {
        stopper.hold(&agent);
    }
    let uri = match &request.target {
        Target::Url(url) | Target::Checked(url, _) => url.text(),
        Target::Unix(_, path) => format!("http://localhost{path}"),
    };
    let mut builder = protocol::Request::builder().method(request.method).uri(uri);
    for (name, value) in &request.headers {
        builder = builder.header(*name, value);
    }
    let sent = if request.body.is_empty() && request.method == "GET" {
        agent.run(builder.body(()).map_err(io::Error::other)?)
    } else {
        agent.run(builder.body(request.body).map_err(io::Error::other)?)
    };
    let response = sent.map_err(|error| match error {
        ureq::Error::Io(error) => error,
        error => io::Error::other(error),
    })?;
    let status = response.status();
    let (parts, body) = response.into_parts();
    Ok(Response {
        status: status.as_u16(),
        reason: status.canonical_reason().unwrap_or("").to_string(),
        headers: parts.headers,
        body: BufReader::new(body.into_reader()),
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

    /// A Unix socket that answers with what it was asked, or with the start
    /// of a stream that never ends.
    fn unix_server(socket: &std::path::Path, endless: bool) {
        let listener = std::os::unix::net::UnixListener::bind(socket).unwrap();
        std::thread::spawn(move || {
            let (mut stream, _) = listener.accept().unwrap();
            let mut reader = BufReader::new(stream.try_clone().unwrap());
            let mut request = String::new();
            let mut line = String::new();
            while reader.read_line(&mut line).unwrap_or(0) > 2 {
                request.push_str(&line);
                line.clear();
            }
            // The body too, before answering: closing on a client still
            // writing it would break its pipe.
            let length = request
                .lines()
                .find_map(|header| {
                    header
                        .to_ascii_lowercase()
                        .strip_prefix("content-length:")
                        .map(str::to_owned)
                })
                .and_then(|value| value.trim().parse().ok())
                .unwrap_or(0);
            let _ = std::io::Read::read_exact(&mut reader, &mut vec![0; length]);
            if endless {
                let _ = stream.write_all(b"HTTP/1.1 200 OK\r\nTransfer-Encoding: chunked\r\n\r\n4\r\ndata\r\n");
                std::thread::sleep(Duration::from_secs(30));
            } else {
                let answer = format!("HTTP/1.1 200 OK\r\nContent-Length: {}\r\n\r\n{request}", request.len());
                let _ = stream.write_all(answer.as_bytes());
            }
        });
    }

    fn folder() -> PathBuf {
        let folder =
            std::env::temp_dir().join(format!("http-{}-{:?}", std::process::id(), std::thread::current().id()));
        std::fs::create_dir_all(&folder).unwrap();
        folder
    }

    #[test]
    fn a_unix_socket_is_spoken_to() {
        let socket = folder().join("model.sock");
        unix_server(&socket, false);
        let mut reply = send(Request::post(
            Target::Unix(socket, "/v1/chat"),
            b"{}",
            Duration::from_secs(5),
        ))
        .unwrap();
        let asked = String::from_utf8(reply.read(1000).unwrap()).unwrap();
        assert!(asked.starts_with("POST /v1/chat HTTP/1.1\r\n"), "{asked}");
    }

    #[test]
    fn only_the_checked_addresses_are_connected_to() {
        let (url, _) = server(vec![b"HTTP/1.1 200 OK\r\nContent-Length: 2\r\n\r\nok".to_vec()]);
        let port = url.rsplit(':').next().unwrap();
        // The name is never looked up.
        let address = Url::parse(&format!("http://model.invalid:{port}/")).unwrap();
        let checked: Vec<SocketAddr> = vec!["127.0.0.1:0".parse().unwrap()];
        let mut reply = send(Request::get(
            Target::Checked(&address, &checked),
            Duration::from_secs(5),
        ))
        .unwrap();
        assert_eq!(reply.read(100).unwrap(), b"ok");
    }

    /// Stops the request after its stream has started, and says how soon it ended.
    fn stopped(target: Target<'static>) -> (bool, Duration) {
        let stopper = Arc::new(Stopper::default());
        let worker = {
            let stopper = stopper.clone();
            std::thread::spawn(move || {
                let mut request = Request::get(target, Duration::from_secs(60));
                request.stopper = Some(&stopper);
                let mut reply = send(request).unwrap();
                while reply.read_line()?.is_some() {}
                io::Result::Ok(())
            })
        };
        std::thread::sleep(Duration::from_millis(300));
        let started = std::time::Instant::now();
        stopper.stop();
        let ended = worker.join().unwrap();
        (ended.is_err(), started.elapsed())
    }

    #[test]
    fn a_stream_stops_at_once_from_another_thread() {
        // A server whose stream never ends.
        let listener = TcpListener::bind("127.0.0.1:0").unwrap();
        let port = listener.local_addr().unwrap().port();
        std::thread::spawn(move || {
            let (mut stream, _) = listener.accept().unwrap();
            let _ = stream.write_all(b"HTTP/1.1 200 OK\r\nTransfer-Encoding: chunked\r\n\r\n4\r\ndata\r\n");
            std::thread::sleep(Duration::from_secs(30));
        });
        let url: &'static Url = Box::leak(Box::new(Url::parse(&format!("http://127.0.0.1:{port}/")).unwrap()));
        let (failed, after) = stopped(Target::Url(url));
        assert!(failed && after < Duration::from_secs(1), "{after:?}");

        let socket = folder().join("endless.sock");
        unix_server(&socket, true);
        let (failed, after) = stopped(Target::Unix(socket, "/"));
        assert!(failed && after < Duration::from_secs(1), "{after:?}");
    }

    #[test]
    fn a_stopped_stopper_stops_later_requests() {
        let (url, _) = server(vec![b"HTTP/1.1 200 OK\r\nContent-Length: 2\r\n\r\nok".to_vec()]);
        let url = Url::parse(&url).unwrap();
        let stopper = Stopper::default();
        stopper.stop();
        let mut request = Request::get(Target::Url(&url), Duration::from_secs(5));
        request.stopper = Some(&stopper);
        assert!(send(request).is_err());
    }
}
