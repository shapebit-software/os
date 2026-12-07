// One question, answered on the D-Bus call that asked it, by the shell or by
// commands; closing the portal's request closes what it opened.

use std::cell::RefCell;
use std::collections::HashMap;
use std::rc::Rc;

use gio::prelude::*;
use glib::{Variant, VariantDict};
use serde_json::Value;

use crate::{interface, socket};

// The portal's responses.
pub const CHOSEN: u32 = 0;
pub const CANCELLED: u32 = 1;
pub const ENDED: u32 = 2;

/// A question's results, by name.
pub type Results = HashMap<String, Variant>;

/// What is answered: the response, and the results.
pub type Answer = (u32, Results);

struct State {
    invocation: Option<gio::DBusMethodInvocation>,
    // Most answers are a response and results; some, the response only.
    response_only: bool,
    registration: Option<gio::RegistrationId>,
    stream: Option<gio::SocketConnection>,
    cancellable: gio::Cancellable,
}

#[derive(Clone)]
pub struct Request(Rc<RefCell<State>>);

impl Request {
    pub fn new(connection: &gio::DBusConnection, invocation: gio::DBusMethodInvocation, handle: &str) -> Self {
        Self::with_reply(connection, invocation, handle, false)
    }

    /// A request answered with the response only.
    pub fn response_only(
        connection: &gio::DBusConnection,
        invocation: gio::DBusMethodInvocation,
        handle: &str,
    ) -> Self {
        Self::with_reply(connection, invocation, handle, true)
    }

    fn with_reply(
        connection: &gio::DBusConnection,
        invocation: gio::DBusMethodInvocation,
        handle: &str,
        response_only: bool,
    ) -> Self {
        let request = Request(Rc::new(RefCell::new(State {
            invocation: Some(invocation),
            response_only,
            registration: None,
            stream: None,
            cancellable: gio::Cancellable::new(),
        })));
        let closing = request.downgrade();
        let registration = connection
            .register_object(handle, &interface("Request"))
            .method_call(move |_, _, _, _, _, _, invocation| {
                invocation.return_value(None);
                if let Some(state) = closing.upgrade() {
                    Request(state).answer(ENDED, Results::new());
                }
            })
            .build()
            .ok();
        request.0.borrow_mut().registration = registration;
        request
    }

    fn downgrade(&self) -> std::rc::Weak<RefCell<State>> {
        Rc::downgrade(&self.0)
    }

    /// Asks the shell; `results_of` turns its answer into the portal's.
    pub fn ask_shell(&self, question: Value, results_of: impl FnOnce(&Value) -> Answer + 'static) {
        let request = self.clone();
        let cancellable = self.0.borrow().cancellable.clone();
        let address = gio::UnixSocketAddress::new(&socket());
        gio::SocketClient::new().connect_async(&address, Some(&cancellable.clone()), move |connected| {
            let Ok(stream) = connected else {
                request.answer(ENDED, Results::new());
                return;
            };
            request.0.borrow_mut().stream = Some(stream.clone());
            let line = format!("{question}\n");
            if stream
                .output_stream()
                .write_all(line.as_bytes(), Some(&cancellable))
                .is_err()
            {
                request.answer(ENDED, Results::new());
                return;
            }
            let lines = gio::DataInputStream::new(&stream.input_stream());
            lines
                .clone()
                .read_line_utf8_async(glib::Priority::DEFAULT, Some(&cancellable), move |read| {
                    let _keep = lines;
                    let answer = match read {
                        Ok(Some(line)) => {
                            serde_json::from_str(&line).unwrap_or_else(|_| Value::Object(Default::default()))
                        }
                        _ => Value::Object(Default::default()),
                    };
                    let (response, results) = results_of(&answer);
                    request.answer(response, results);
                });
        });
    }

    /// Runs a command: its output, or None if it failed.
    pub async fn run(argv: &[&str]) -> Option<Vec<u8>> {
        let argv: Vec<&std::ffi::OsStr> = argv.iter().map(std::ffi::OsStr::new).collect();
        let flags = gio::SubprocessFlags::STDOUT_PIPE | gio::SubprocessFlags::STDERR_SILENCE;
        let process = gio::Subprocess::newv(&argv, flags).ok()?;
        let (out, _) = process.communicate_future(None).await.ok()?;
        process
            .is_successful()
            .then(|| out.map(|b| b.to_vec()).unwrap_or_default())
    }

    pub fn answer(&self, response: u32, results: Results) {
        let mut state = self.0.borrow_mut();
        let Some(invocation) = state.invocation.take() else {
            return;
        };
        let connection = invocation.connection();
        let reply = if state.response_only {
            (response,).to_variant()
        } else {
            (response, results).to_variant()
        };
        invocation.return_value(Some(&reply));
        if let Some(registration) = state.registration.take() {
            let _ = connection.unregister_object(registration);
        }
        state.cancellable.cancel();
        if let Some(stream) = state.stream.take() {
            let _ = stream.close(gio::Cancellable::NONE);
        }
    }
}

/// A string option, or "".
pub fn text(options: &VariantDict, key: &str) -> String {
    options.lookup::<String>(key).ok().flatten().unwrap_or_default()
}

/// A boolean option, or `otherwise`.
pub fn flag(options: &VariantDict, key: &str, otherwise: bool) -> bool {
    options.lookup::<bool>(key).ok().flatten().unwrap_or(otherwise)
}

/// A string parameter, by its place.
pub fn arg(parameters: &Variant, index: usize) -> String {
    parameters.child_value(index).str().unwrap_or_default().to_string()
}

/// The options parameter, by its place.
pub fn options(parameters: &Variant, index: usize) -> VariantDict {
    VariantDict::new(Some(&parameters.child_value(index)))
}

/// Whether a JSON value counts as yes, as Python's truth does.
pub fn truthy(value: Option<&Value>) -> bool {
    match value {
        None | Some(Value::Null) => false,
        Some(Value::Bool(b)) => *b,
        Some(Value::Number(n)) => n.as_f64() != Some(0.0),
        Some(Value::String(s)) => !s.is_empty(),
        Some(Value::Array(a)) => !a.is_empty(),
        Some(Value::Object(o)) => !o.is_empty(),
    }
}

/// A question's response (Question.qml): granted, refused or dismissed, or
/// ended unanswered.
pub fn asked(answer: &Value) -> u32 {
    if truthy(answer.get("granted")) {
        CHOSEN
    } else if truthy(Some(answer)) {
        CANCELLED
    } else {
        ENDED
    }
}

/// A string from a JSON answer, or "".
pub fn field<'a>(answer: &'a Value, key: &str) -> &'a str {
    answer.get(key).and_then(Value::as_str).unwrap_or("")
}

/// A file's URI.
pub fn uri(path: &str) -> String {
    gio::File::for_path(path).uri().to_string()
}
