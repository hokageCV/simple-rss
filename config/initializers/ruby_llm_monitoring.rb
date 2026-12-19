# ruby_llm-monitoring 0.4 expects the flat token fields and user metadata from RubyLLM 1.x.
module RubyLlmMonitoringChatEvents
  def call(event)
    return unless event.name == "chat.ruby_llm"

    payload = event.payload
    user_id = payload[:chat].owner&.id

    event = event.dup
    event.payload = payload.slice(:provider, :model, :response_model, :message_count, :temperature, :streaming, :exception)
    event.payload.merge!((payload[:response_tokens] || payload[:tokens]).to_h)
    event.payload[:metadata] = { user_id: user_id } if user_id
    event.payload[:cost] = payload[:cost]&.total
    super(event)
  end
end

module RubyLlmMonitoringChatCost
  private

  def set_cost
    self.cost = payload.fetch("cost", cost || 0.0)
  end
end

RubyLLM::Monitoring::EventSubscriber.prepend(RubyLlmMonitoringChatEvents)

Rails.application.config.to_prepare do
  RubyLLM::Monitoring::Event.prepend(RubyLlmMonitoringChatCost)
end
