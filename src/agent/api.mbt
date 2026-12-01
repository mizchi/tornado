///|
/// ApiBackend uses LLM API providers (Anthropic, OpenAI)
pub struct ApiBackend {
  provider : @llm.BoxedProvider
}

///|
/// Create an ApiBackend with an Anthropic provider
pub fn ApiBackend::anthropic(
  api_key : String,
  model~ : String = @llm.default_anthropic_model,
) -> ApiBackend {
  let provider = @anthropic.AnthropicProvider::new(api_key, model~)
  { provider: @llm.BoxedProvider::new(provider), }
}

///|
/// Create an ApiBackend with an OpenAI provider
pub fn ApiBackend::openai(
  api_key : String,
  model~ : String = @llm.default_openai_model,
) -> ApiBackend {
  let provider = @openai.OpenAIProvider::new(api_key, model~)
  { provider: @llm.BoxedProvider::new(provider), }
}

///|
/// Create an ApiBackend from a BoxedProvider
pub fn ApiBackend::from_provider(provider : @llm.BoxedProvider) -> ApiBackend {
  { provider, }
}

///|
/// AgentBackend implementation for ApiBackend
impl AgentBackend for ApiBackend with fn run(
  self,
  task,
  system_prompt,
  on_output,
) {
  on_output(@types.AgentEvent::StatusChange(@types.AgentStatus::Running))
  let messages : Array[@llm.Message] = []
  if !system_prompt.is_empty() {
    messages.push({
      role: System,
      content: [@llm.ContentBlock::Text(system_prompt)],
    })
  }
  messages.push({ role: User, content: [@llm.ContentBlock::Text(task)], })
  let buf = StringBuilder::new()
  let line_buf = OutputLineBuffer::new()
  let mut has_error = false
  let error_buf = StringBuilder::new()
  let handler : @llm.StreamHandler = {
    on_event: fn(event) {
      match event {
        TextDelta(s) => {
          buf.write_string(s)
          line_buf.push(s, fn(line) {
            on_output(@types.AgentEvent::OutputLine(line))
          })
        }
        Error(msg) => {
          has_error = true
          error_buf.write_string(msg)
          on_output(
            @types.AgentEvent::StatusChange(@types.AgentStatus::Failed(msg)),
          )
        }
        _ => ()
      }
    },
  }
  self.provider.stream(messages, [], handler)
  line_buf.flush(fn(line) { on_output(@types.AgentEvent::OutputLine(line)) })
  let content = buf.to_string()
  if has_error {
    let err = error_buf.to_string()
    { content, status: @types.AgentStatus::Failed(err), error: Some(err), }
  } else {
    on_output(@types.AgentEvent::StatusChange(@types.AgentStatus::Completed))
    { content, status: Completed, error: None, }
  }
}

///|
/// AgentBackend implementation for ApiBackend
impl AgentBackend for ApiBackend with fn name(_self) {
  "api"
}

///|
impl AgentBackend for ApiBackend with fn set_session_id(_self, _sid) {

}

///|
impl AgentBackend for ApiBackend with fn get_session_id(_self) {
  ""
}

///|
/// Wrap in BoxedBackend for dynamic dispatch
pub fn ApiBackend::boxed(self : ApiBackend) -> BoxedBackend {
  BoxedBackend::new(self)
}
