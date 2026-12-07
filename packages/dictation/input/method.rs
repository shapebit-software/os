// The Wayland input method, zwp_input_method_v2, as much as dictation needs:
// what the field with the focus is, and the text and drafts that go into it.
// Its events are read on a thread of their own, which tells the main one the
// field as it stands at each "done"; requests go from the main one.

use std::sync::mpsc::Sender;

use wayland_client::protocol::{wl_registry, wl_seat};
use wayland_client::{Connection, Dispatch, EventQueue, QueueHandle, WEnum};
use wayland_protocols_misc::zwp_input_method_v2::client::{
    zwp_input_method_manager_v2::ZwpInputMethodManagerV2,
    zwp_input_method_v2::{Event as MethodEvent, ZwpInputMethodV2},
};

use crate::Event;
use crate::text::spaced;

// zwp_text_input_v3's purposes and hints that mean a secret.
const PURPOSE_PASSWORD: u32 = 8;
const PURPOSE_PIN: u32 = 9;
const HINT_SENSITIVE: u32 = 0x40;

/// The field with the focus, as the compositor last told it.
#[derive(Clone, Debug, Default)]
pub struct Field {
    pub active: bool,
    purpose: u32,
    hint: u32,
    /// The character before the cursor, if any and nothing is selected.
    before: Option<char>,
    /// All the text before the cursor, as the field tells it, or None.
    pub told_before: Option<String>,
    /// A field's focus, counted, so that another one, or the same one
    /// again, is seen as a move.
    pub activations: u64,
    /// The "done"s, which each request's commit names.
    pub commits: u32,
}

impl Field {
    pub fn secret(&self) -> bool {
        self.active
            && (self.purpose == PURPOSE_PASSWORD || self.purpose == PURPOSE_PIN || self.hint & HINT_SENSITIVE != 0)
    }
}

/// What the input method holds: the connection, and once bound, the input
/// method; and the field.
#[derive(Default)]
pub struct Method {
    connection: Option<Connection>,
    method: Option<ZwpInputMethodV2>,
    pub field: Field,
}

impl Method {
    /// Connects to the compositor, if there is one, and has its events read
    /// and told on `events`.
    pub fn connect(events: Sender<Event>) -> Method {
        let Ok(connection) = Connection::connect_to_env() else {
            return Method::default();
        };
        let mut queue: EventQueue<Reader> = connection.new_event_queue();
        connection.display().get_registry(&queue.handle(), ());
        std::thread::spawn(move || {
            let mut reader = Reader {
                events,
                seat: None,
                manager: None,
                bound: false,
                pending: Pending::default(),
                field: Field::default(),
            };
            while queue.blocking_dispatch(&mut reader).is_ok() {}
            let _ = reader.events.send(Event::Gone);
        });
        Method {
            connection: Some(connection),
            ..Method::default()
        }
    }

    pub fn connected(&self) -> bool {
        self.connection.is_some()
    }

    pub fn bound(&mut self, method: ZwpInputMethodV2) {
        self.method = Some(method);
    }

    /// The compositor has gone.
    pub fn gone(&mut self) {
        self.field.active = false;
        self.method = None;
        self.connection = None;
    }

    /// Sends what `requests` asks of the input method, then its commit.
    fn send(&self, requests: impl FnOnce(&ZwpInputMethodV2)) {
        let (Some(connection), Some(method)) = (&self.connection, &self.method) else {
            return;
        };
        requests(method);
        method.commit(self.field.commits);
        let _ = connection.flush();
    }

    /// With the space it may need; it takes the place of the draft, as a
    /// commit with no draft of its own leaves none.
    pub fn commit(&self, text: &str) {
        let text = spaced(self.field.before, text);
        self.send(|method| method.commit_string(text));
    }

    /// The `length` bytes before the cursor, then `text` in their place: in
    /// the field, or shown there as a draft; what was shown is gone either way.
    pub fn replace(&self, length: u32, text: &str, draft: bool) {
        self.send(|method| {
            if length > 0 {
                method.delete_surrounding_text(length, 0);
            }
            if draft {
                let end = text.len() as i32;
                method.set_preedit_string(text.to_string(), end, end);
            } else {
                method.commit_string(text.to_string());
            }
        });
    }

    /// Shown in the field, where it would go, and not yet in it; "" takes it away.
    pub fn draft(&self, text: &str) {
        let text = if text.is_empty() {
            String::new()
        } else {
            spaced(self.field.before, text)
        };
        let end = text.len() as i32;
        self.send(|method| method.set_preedit_string(text, end, end));
    }
}

/// What a field's events change, until its "done".
#[derive(Default)]
struct Pending {
    active: Option<bool>,
    purpose: Option<u32>,
    hint: Option<u32>,
    before: Option<Option<char>>,
    told_before: Option<Option<String>>,
}

/// The thread that reads the compositor's events.
struct Reader {
    events: Sender<Event>,
    seat: Option<u32>,
    manager: Option<u32>,
    bound: bool,
    pending: Pending,
    field: Field,
}

impl Reader {
    fn tell(&self, event: Event) {
        let _ = self.events.send(event);
    }
}

/// UTF-8 bytes as text, without a character they cut.
fn text_of(bytes: &[u8]) -> String {
    match std::str::from_utf8(bytes) {
        Ok(text) => text.to_string(),
        Err(error) => String::from_utf8_lossy(&bytes[..error.valid_up_to()]).into_owned(),
    }
}

impl Dispatch<wl_registry::WlRegistry, ()> for Reader {
    fn event(
        reader: &mut Self,
        registry: &wl_registry::WlRegistry,
        event: wl_registry::Event,
        _: &(),
        _: &Connection,
        queue: &QueueHandle<Self>,
    ) {
        let wl_registry::Event::Global { name, interface, .. } = event else {
            return;
        };
        match interface.as_str() {
            "wl_seat" => reader.seat = Some(name),
            "zwp_input_method_manager_v2" => reader.manager = Some(name),
            _ => return,
        }
        if let (Some(seat), Some(manager), false) = (reader.seat, reader.manager, reader.bound) {
            reader.bound = true;
            let seat: wl_seat::WlSeat = registry.bind(seat, 1, queue, ());
            let manager: ZwpInputMethodManagerV2 = registry.bind(manager, 1, queue, ());
            let method = manager.get_input_method(&seat, queue, ());
            reader.tell(Event::Bound(method));
        }
    }
}

impl Dispatch<ZwpInputMethodV2, ()> for Reader {
    fn event(
        reader: &mut Self,
        _: &ZwpInputMethodV2,
        event: MethodEvent,
        _: &(),
        _: &Connection,
        _: &QueueHandle<Self>,
    ) {
        let pending = &mut reader.pending;
        match event {
            MethodEvent::Activate => {
                *pending = Pending {
                    active: Some(true),
                    purpose: Some(0),
                    hint: Some(0),
                    before: Some(None),
                    told_before: Some(None),
                };
                reader.field.activations += 1;
            }
            MethodEvent::Deactivate => pending.active = Some(false),
            MethodEvent::SurroundingText { text, cursor, anchor } => {
                // A selection is replaced, so what comes before it does not count.
                let before = (cursor == anchor).then(|| {
                    let bytes = text.as_bytes();
                    text_of(&bytes[..(cursor as usize).min(bytes.len())])
                });
                pending.before = Some(before.as_ref().and_then(|b| b.chars().last()));
                pending.told_before = Some(before);
            }
            MethodEvent::ContentType { hint, purpose } => {
                pending.hint = Some(number(hint));
                pending.purpose = Some(number(purpose));
            }
            MethodEvent::Done => {
                let pending = std::mem::take(pending);
                let field = &mut reader.field;
                field.commits += 1;
                field.active = pending.active.unwrap_or(field.active);
                field.purpose = pending.purpose.unwrap_or(field.purpose);
                field.hint = pending.hint.unwrap_or(field.hint);
                field.before = pending.before.unwrap_or(field.before);
                field.told_before = pending.told_before.unwrap_or(field.told_before.take());
                reader.tell(Event::Field(reader.field.clone()));
            }
            // Another input method runs.
            MethodEvent::Unavailable => {
                reader.field.active = false;
                reader.tell(Event::Field(reader.field.clone()));
            }
            _ => {}
        }
    }
}

/// A protocol enum's number, known to this side or not.
fn number<T: Into<u32>>(value: WEnum<T>) -> u32 {
    match value {
        WEnum::Value(value) => value.into(),
        WEnum::Unknown(value) => value,
    }
}

impl Dispatch<wl_seat::WlSeat, ()> for Reader {
    fn event(_: &mut Self, _: &wl_seat::WlSeat, _: wl_seat::Event, _: &(), _: &Connection, _: &QueueHandle<Self>) {}
}

impl Dispatch<ZwpInputMethodManagerV2, ()> for Reader {
    fn event(
        _: &mut Self,
        _: &ZwpInputMethodManagerV2,
        _: <ZwpInputMethodManagerV2 as wayland_client::Proxy>::Event,
        _: &(),
        _: &Connection,
        _: &QueueHandle<Self>,
    ) {
    }
}
