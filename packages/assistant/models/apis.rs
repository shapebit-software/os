// The three chat APIs a model speaks, each streamed and with tools: "chat",
// OpenAI's /chat/completions, which llama-server and OpenAI offer;
// "anthropic", Claude's /messages; and "responses", OpenAI's /responses,
// which a ChatGPT plan answers on. The assistant hands every one the
// conversation as the chat API has it: system, user (text, or parts with
// pictures), assistant (with tool_calls), and tool messages; each builder
// here turns it into its own request, and each reader reads its stream.

use std::collections::BTreeMap;

use serde_json::{Map, Value, json};

use crate::models::{Call, Failure};
use crate::system::{fill, first};
use crate::translations::tr;

fn text(value: &Value, key: &str) -> String {
    value.get(key).and_then(Value::as_str).unwrap_or("").to_string()
}

fn systems(messages: &[Value]) -> String {
    messages
        .iter()
        .filter(|m| m["role"] == "system")
        .map(|m| text(m, "content"))
        .collect::<Vec<_>>()
        .join("\n\n")
}

/// A message's content as text and pictures: ("text", text) or ("image",
/// its data URL).
fn pictures(content: &Value) -> Vec<(&'static str, String)> {
    match content {
        Value::String(text) if text.is_empty() => Vec::new(),
        Value::String(text) => vec![("text", text.clone())],
        Value::Array(parts) => parts
            .iter()
            .map(|p| {
                if p["type"] == "image_url" {
                    (
                        "image",
                        p.pointer("/image_url/url")
                            .and_then(Value::as_str)
                            .unwrap_or("")
                            .to_string(),
                    )
                } else {
                    ("text", text(p, "text"))
                }
            })
            .collect(),
        _ => Vec::new(),
    }
}

fn calls(message: &Value) -> Vec<Value> {
    message
        .get("tool_calls")
        .and_then(Value::as_array)
        .cloned()
        .unwrap_or_default()
}

fn arguments_of(call: &Value) -> String {
    let arguments = call
        .pointer("/function/arguments")
        .and_then(Value::as_str)
        .unwrap_or("");
    if arguments.is_empty() {
        "{}".into()
    } else {
        arguments.into()
    }
}

/// The endpoint, and the request, for the API.
pub fn build(
    api: &str,
    messages: &[Value],
    tools: &Value,
    options: &Map<String, Value>,
) -> (&'static str, Map<String, Value>) {
    let has_tools = tools.as_array().is_some_and(|t| !t.is_empty());
    let function = |t: &Value, name: &str| t.pointer(&format!("/function/{name}")).cloned().unwrap_or(Value::Null);
    match api {
        "anthropic" => {
            let mut turns: Vec<Value> = Vec::new();
            let mut add = |role: &str, blocks: Vec<Value>| {
                if blocks.is_empty() {
                    return;
                }
                if let Some(last) = turns.last_mut().filter(|t| t["role"] == role) {
                    last["content"].as_array_mut().unwrap().extend(blocks);
                } else {
                    turns.push(json!({"role": role, "content": blocks}));
                }
            };
            for message in messages {
                match message["role"].as_str() {
                    Some("user") => {
                        let mut blocks = Vec::new();
                        for (kind, value) in pictures(&message["content"]) {
                            if kind == "text" && !value.is_empty() {
                                blocks.push(json!({"type": "text", "text": value}));
                            } else if kind == "image" {
                                let value = value.strip_prefix("data:").unwrap_or(&value);
                                let (media, data) = value.split_once(";base64,").unwrap_or((value, ""));
                                blocks.push(json!({"type": "image", "source": {"type": "base64", "media_type": media, "data": data}}));
                            }
                        }
                        add("user", blocks);
                    }
                    Some("assistant") => {
                        let said = text(message, "content");
                        let mut blocks = if said.is_empty() {
                            Vec::new()
                        } else {
                            vec![json!({"type": "text", "text": said})]
                        };
                        for call in calls(message) {
                            let input: Value = serde_json::from_str(&arguments_of(&call)).unwrap_or_else(|_| json!({}));
                            blocks.push(json!({"type": "tool_use", "id": call["id"], "name": call["function"]["name"], "input": input}));
                        }
                        add("assistant", blocks);
                    }
                    Some("tool") => add(
                        "user",
                        vec![
                            json!({"type": "tool_result", "tool_use_id": message["tool_call_id"], "content": message["content"]}),
                        ],
                    ),
                    _ => {}
                }
            }
            let mut body = Map::new();
            body.insert("system".into(), json!(systems(messages)));
            body.insert("messages".into(), json!(turns));
            body.insert("max_tokens".into(), json!(4096));
            body.insert("stream".into(), json!(true));
            if let Some(temperature) = options.get("temperature").and_then(Value::as_f64) {
                body.insert("temperature".into(), json!(temperature.min(1.0)));
            }
            if has_tools {
                let listed: Vec<Value> = tools
                    .as_array()
                    .unwrap()
                    .iter()
                    .map(|t| json!({"name": function(t, "name"), "description": function(t, "description"), "input_schema": function(t, "parameters")}))
                    .collect();
                body.insert("tools".into(), json!(listed));
            }
            ("/messages", body)
        }
        "responses" => {
            // A ChatGPT plan takes no temperature, nor a system message: the
            // instructions say it.
            let mut items = Vec::new();
            for message in messages {
                match message["role"].as_str() {
                    Some("user") => {
                        if message["content"].is_string() {
                            items.push(json!({"role": "user", "content": message["content"]}));
                        } else {
                            let parts: Vec<Value> = pictures(&message["content"])
                                .into_iter()
                                .map(|(kind, value)| {
                                    if kind == "text" {
                                        json!({"type": "input_text", "text": value})
                                    } else {
                                        json!({"type": "input_image", "image_url": value})
                                    }
                                })
                                .collect();
                            items.push(json!({"role": "user", "content": parts}));
                        }
                    }
                    Some("assistant") => {
                        let said = text(message, "content");
                        if !said.is_empty() {
                            items.push(json!({"role": "assistant", "content": said}));
                        }
                        for call in calls(message) {
                            items.push(json!({"type": "function_call", "call_id": call["id"], "name": call["function"]["name"],
                                              "arguments": arguments_of(&call)}));
                        }
                    }
                    Some("tool") => items.push(
                        json!({"type": "function_call_output", "call_id": message["tool_call_id"], "output": message["content"]}),
                    ),
                    _ => {}
                }
            }
            let mut body = Map::new();
            body.insert("instructions".into(), json!(systems(messages)));
            body.insert("input".into(), json!(items));
            body.insert("store".into(), json!(false));
            body.insert("stream".into(), json!(true));
            if has_tools {
                let listed: Vec<Value> = tools
                    .as_array()
                    .unwrap()
                    .iter()
                    .map(|t| json!({"type": "function", "name": function(t, "name"), "description": function(t, "description"),
                                    "parameters": function(t, "parameters")}))
                    .collect();
                body.insert("tools".into(), json!(listed));
            }
            ("/responses", body)
        }
        _ => {
            let mut body = Map::new();
            body.insert("messages".into(), json!(messages));
            body.insert("stream".into(), json!(true));
            for (key, value) in options {
                body.insert(key.clone(), value.clone());
            }
            if has_tools {
                body.insert("tools".into(), tools.clone());
            }
            ("/chat/completions", body)
        }
    }
}

/// What a ChatGPT plan's refusal means for people.
pub fn plan_error(code: &str, detail: &str) -> String {
    match code {
        "subscription_sharing_usage_limit_exceeded" => {
            "Your ChatGPT plan's usage limit is reached for now. See how much is left at chatgpt.com/settings/usage."
                .into()
        }
        "subscription_sharing_user_not_eligible" | "subscription_sharing_route_not_supported" => {
            "Your ChatGPT plan can't be used here. Plus and Pro can.".into()
        }
        "subscription_sharing_usage_unavailable" | "subscription_sharing_user_unavailable" => {
            "ChatGPT can't answer on your plan right now; try again in a moment.".into()
        }
        "subscription_sharing_invalid_user"
        | "chatpass_v2_scope_not_authorized"
        | "chatpass_v2_invalid_authorization_context" => {
            tr("Sign in to ChatGPT again in Settings > Assistant > Models.")
        }
        _ => first(
            &format!("ChatGPT refused: {}", if detail.is_empty() { code } else { detail }),
            240,
        ),
    }
}

/// Whether an error's code is a ChatGPT plan's.
pub fn of_plan(code: &str) -> bool {
    code.starts_with("subscription_sharing") || code.starts_with("chatpass")
}

/// How an API's stream is read: feed takes each event, and says whether the
/// answer ended; check fails an answer that didn't end as it should.
pub struct Reader<'a> {
    api: String,
    name: String,
    on_text: &'a mut dyn FnMut(&str),
    pub text: String,
    calls: BTreeMap<i64, Call>,
    ended: bool,
}

impl<'a> Reader<'a> {
    pub fn new(api: &str, name: &str, on_text: &'a mut dyn FnMut(&str)) -> Self {
        Reader {
            api: api.into(),
            name: name.into(),
            on_text,
            text: String::new(),
            calls: BTreeMap::new(),
            ended: false,
        }
    }

    fn said(&mut self, piece: &str) {
        self.text.push_str(piece);
        (self.on_text)(piece);
    }

    fn failed(&self, message: &str) -> Failure {
        Failure::Unavailable(fill(
            &tr("{name} failed: {error}"),
            &[("name", &self.name), ("error", &first(message, 200))],
        ))
    }

    fn lost(&self) -> Failure {
        Failure::Unavailable(fill(&tr("The connection to {name} was lost."), &[("name", &self.name)]))
    }

    pub fn feed(&mut self, chunk: &Value) -> Result<bool, Failure> {
        let kind = chunk.get("type").and_then(Value::as_str).unwrap_or("");
        match self.api.as_str() {
            "anthropic" => match kind {
                "error" => return Err(self.failed(&text(chunk.get("error").unwrap_or(&Value::Null), "message"))),
                "content_block_start" if chunk["content_block"]["type"] == "tool_use" => {
                    let block = &chunk["content_block"];
                    let index = chunk["index"].as_i64().unwrap_or(0);
                    self.calls.insert(
                        index,
                        Call {
                            id: text(block, "id"),
                            name: text(block, "name"),
                            arguments: String::new(),
                        },
                    );
                }
                "content_block_delta" => {
                    let delta = &chunk["delta"];
                    if delta["type"] == "text_delta" {
                        self.said(&text(delta, "text"));
                    } else if delta["type"] == "input_json_delta" {
                        if let Some(call) = self.calls.get_mut(&chunk["index"].as_i64().unwrap_or(-1)) {
                            call.arguments.push_str(&text(delta, "partial_json"));
                        }
                    }
                }
                "message_stop" => {
                    self.ended = true;
                    return Ok(true);
                }
                _ => {}
            },
            "responses" => match kind {
                "response.output_text.delta" => self.said(&text(chunk, "delta")),
                "response.output_item.done" if chunk["item"]["type"] == "function_call" => {
                    let item = &chunk["item"];
                    let index = self.calls.len() as i64;
                    self.calls.insert(
                        index,
                        Call {
                            id: text(item, "call_id"),
                            name: text(item, "name"),
                            arguments: text(item, "arguments"),
                        },
                    );
                }
                "response.failed" | "error" => {
                    let error = chunk
                        .pointer("/response/error")
                        .filter(|e| !e.is_null())
                        .or_else(|| chunk.get("error").filter(|e| !e.is_null()))
                        .unwrap_or(chunk);
                    let (code, message) = (text(error, "code"), text(error, "message"));
                    return Err(Failure::Unavailable(if of_plan(&code) {
                        plan_error(&code, &message)
                    } else {
                        first(
                            &format!(
                                "{} failed: {}",
                                self.name,
                                if message.is_empty() { &code } else { &message }
                            ),
                            240,
                        )
                    }));
                }
                "response.completed" | "response.incomplete" => {
                    self.ended = true;
                    return Ok(true);
                }
                _ => {}
            },
            _ => {
                if let Some(error) = chunk.get("error") {
                    let message = if error.is_object() {
                        text(error, "message")
                    } else {
                        error.as_str().map_or_else(|| error.to_string(), str::to_string)
                    };
                    return Err(self.failed(&message));
                }
                for choice in chunk.get("choices").and_then(Value::as_array).into_iter().flatten() {
                    let delta = &choice["delta"];
                    let piece = text(delta, "content");
                    if !piece.is_empty() {
                        self.said(&piece);
                    }
                    for call in delta.get("tool_calls").and_then(Value::as_array).into_iter().flatten() {
                        let index = call
                            .get("index")
                            .and_then(Value::as_i64)
                            .unwrap_or(self.calls.len() as i64);
                        let held = self.calls.entry(index).or_default();
                        let id = text(call, "id");
                        if !id.is_empty() {
                            held.id = id;
                        }
                        held.name
                            .push_str(call.pointer("/function/name").and_then(Value::as_str).unwrap_or(""));
                        held.arguments.push_str(
                            call.pointer("/function/arguments")
                                .and_then(Value::as_str)
                                .unwrap_or(""),
                        );
                    }
                }
            }
        }
        Ok(false)
    }

    /// The tool calls, in their order, once the answer ended as it should.
    pub fn finish(self) -> Result<(String, Vec<Call>), Failure> {
        if self.api != "chat" && !self.ended {
            return Err(self.lost());
        }
        let calls = self
            .calls
            .into_values()
            .enumerate()
            .map(|(number, mut call)| {
                if call.id.is_empty() {
                    call.id = format!("call-{number}");
                }
                if call.arguments.is_empty() {
                    call.arguments = "{}".into();
                }
                call
            })
            .collect();
        Ok((self.text, calls))
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    fn conversation() -> Vec<Value> {
        let picture = json!({"type": "image_url", "image_url": {"url": "data:image/jpeg;base64,SlBFRw=="}});
        vec![
            json!({"role": "system", "content": "Be brief."}),
            json!({"role": "user", "content": "look"}),
            json!({"role": "assistant", "content": "", "tool_calls": [{"id": "c1", "type": "function",
                   "function": {"name": "look_at_screen", "arguments": "{\"workspace\": 0}"}}]}),
            json!({"role": "tool", "tool_call_id": "c1", "content": "A picture follows."}),
            json!({"role": "user", "content": [{"type": "text", "text": "[The pictures]"}, picture]}),
        ]
    }

    fn options(temperature: f64) -> Map<String, Value> {
        json!({"temperature": temperature}).as_object().unwrap().clone()
    }

    #[test]
    fn claude_gets_pictures_and_tools_in_its_own_shape() {
        let (endpoint, claude) = build("anthropic", &conversation(), &json!([]), &options(1.5));
        assert_eq!(endpoint, "/messages");
        assert_eq!(
            (claude["system"].clone(), claude["temperature"].clone()),
            (json!("Be brief."), json!(1.0))
        );
        let roles: Vec<&Value> = claude["messages"]
            .as_array()
            .unwrap()
            .iter()
            .map(|t| &t["role"])
            .collect();
        assert_eq!(roles, [&json!("user"), &json!("assistant"), &json!("user")]);
        assert_eq!(claude["messages"][1]["content"][0]["input"], json!({"workspace": 0}));
        assert_eq!(
            claude["messages"][2]["content"],
            json!([{"type": "tool_result", "tool_use_id": "c1", "content": "A picture follows."},
                   {"type": "text", "text": "[The pictures]"},
                   {"type": "image", "source": {"type": "base64", "media_type": "image/jpeg", "data": "SlBFRw=="}}])
        );
    }

    #[test]
    fn a_chatgpt_plan_gets_instructions_and_no_temperature() {
        let tools = json!([{"type": "function", "function": {"name": "f", "description": "d", "parameters": {}}}]);
        let (endpoint, plan) = build("responses", &conversation(), &tools, &options(0.8));
        assert_eq!(endpoint, "/responses");
        assert!(plan["instructions"] == "Be brief." && !plan.contains_key("temperature") && plan["store"] == false);
        assert_eq!(
            plan["tools"],
            json!([{"type": "function", "name": "f", "description": "d", "parameters": {}}])
        );
        let input = plan["input"].as_array().unwrap();
        assert_eq!(
            input[1],
            json!({"type": "function_call", "call_id": "c1", "name": "look_at_screen", "arguments": "{\"workspace\": 0}"})
        );
        assert_eq!(
            input.last().unwrap(),
            &json!({"role": "user", "content": [{"type": "input_text", "text": "[The pictures]"},
                                                 {"type": "input_image", "image_url": "data:image/jpeg;base64,SlBFRw=="}]})
        );
    }

    #[test]
    fn the_chat_api_gets_the_conversation_as_it_is_with_the_options() {
        let (_, body) = build("chat", &conversation()[..2], &json!([]), &options(0.2));
        assert_eq!(
            Value::Object(body),
            json!({"messages": conversation()[..2], "stream": true, "temperature": 0.2})
        );
    }

    #[test]
    fn each_stream_is_read_into_text_and_calls() {
        let mut heard = String::new();
        let mut on_text = |piece: &str| heard.push_str(piece);
        let mut chat = Reader::new("chat", "Model", &mut on_text);
        chat.feed(&json!({"choices": [{"delta": {"content": "Hi"}}]})).unwrap();
        chat.feed(&json!({"choices": [{"delta": {"tool_calls": [{"index": 0, "id": "a", "function": {"name": "get_", "arguments": "{"}}]}}]})).unwrap();
        chat.feed(&json!({"choices": [{"delta": {"tool_calls": [{"index": 0, "function": {"name": "status", "arguments": "}"}}]}}]})).unwrap();
        let (text, calls) = chat.finish().unwrap();
        assert_eq!(
            (text.as_str(), calls),
            (
                "Hi",
                vec![Call {
                    id: "a".into(),
                    name: "get_status".into(),
                    arguments: "{}".into()
                }]
            )
        );
        assert_eq!(heard, "Hi");

        let mut quiet = |_: &str| {};
        let unfinished = Reader::new("anthropic", "Claude", &mut quiet);
        assert!(
            matches!(unfinished.finish(), Err(Failure::Unavailable(e)) if e == "The connection to Claude was lost.")
        );
        let mut quiet = |_: &str| {};
        let mut plan = Reader::new("responses", "GPT", &mut quiet);
        let refused = plan.feed(&json!({"type": "response.failed", "response": {"error": {"code": "subscription_sharing_usage_limit_exceeded"}}}));
        assert!(matches!(refused, Err(Failure::Unavailable(e)) if e.contains("usage limit is reached")));
    }
}
