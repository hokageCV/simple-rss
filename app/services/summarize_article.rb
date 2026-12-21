class SummarizeArticle
  def initialize(article)
    @article = article
    @instructions = summarize_instructions
    @provider = article.user.provider
    @model = article.user.model
    @user_context = article.user.llm_context
  end

  def call
    chat = @user_context
      .chat(model: @model, provider: @provider.to_sym)
      .with_owner(@article.user)
      .with_instructions(@instructions)

    # OpenAI reasoning models can reject temperature at their default reasoning effort.
    chat.with_temperature(0.4) unless @provider == "openai" && chat.model.capabilities.include?("reasoning")
    response = chat.ask(@article.content)

    @article.summary = Kramdown::Document.new(response.content).to_html
    @article.save
  rescue RubyLLM::Error => e
    handle_gem_error(e)
  end

  private

  def summarize_instructions
    ENV.fetch("SUMMARIZE_INSTRUCTIONS")
  end

  def handle_gem_error(error)
    case error
    when RubyLLM::UnauthorizedError
      raise "Invalid API Key."
    when RubyLLM::RateLimitError
      raise "Rate limit exceeded."
    else
      raise "AI Error: #{error.message}"
    end
  end
end
