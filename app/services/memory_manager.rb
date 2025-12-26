# frozen_string_literal: true

# MemoryManager - Agent-level memory storage and retrieval
#
# Handles both storage and retrieval of conversation memories.
# Can be instantiated separately for each (storage vs retrieval) or combined.
#
# Storage backends:
#   - context_window: Simple - what we have (in-conversation)
#   - vector_db: Semantic search (Pinecone, Weaviate, etc.)
#   - notion: Structured docs in Notion
#   - local_files: Markdown files
#
# Retrieval strategies:
#   - granular: Detailed for specific topics
#   - concise: Summaries for context
#   - hybrid: Mix based on relevance scores
#
class MemoryManager < PrimitiveService
  # Storage backend adapters
  STORAGE_BACKENDS = %i[context_window vector_db notion local_files].freeze

  # Retrieval strategies
  RETRIEVAL_STRATEGIES = %i[granular concise hybrid semantic].freeze

  def self.primitive_type
    :memory_manager
  end

  def self.defaults
    {
      blocking: false, # Async by default
      priority: :default,
      timeout: 45,
      retryable: true,
      max_retries: 1
    }
  end

  def initialize(conversation, mode: :both, config_overrides: {})
    super(conversation, config_overrides: config_overrides)
    @mode = mode # :storage, :retrieval, or :both
    @backends = []
  end

  # Configure storage backends
  def with_backends(*backends)
    @backends = backends.map(&:to_sym) & STORAGE_BACKENDS
    self
  end

  # --- Storage Operations ---

  # Store memories from conversation
  def store(memories, backend: :context_window)
    validate_backend!(backend)

    case backend
    when :context_window
      store_to_context_window(memories)
    when :vector_db
      store_to_vector_db(memories)
    when :notion
      store_to_notion(memories)
    when :local_files
      store_to_local_files(memories)
    end
  end

  # Store with different granularity per topic
  def store_granular(topic_memories)
    # topic_memories = { "topic1" => { granularity: :high, content: "..." }, ... }
    topic_memories.each_value do |config|
      processed = process_for_granularity(config[:content], config[:granularity])
      store(processed, backend: config[:backend] || :context_window)
    end
  end

  # --- Retrieval Operations ---

  # Retrieve relevant memories for a query
  def retrieve(query, strategy: :hybrid, limit: 5)
    validate_strategy!(strategy)

    case strategy
    when :granular
      retrieve_granular(query, limit)
    when :concise
      retrieve_concise(query, limit)
    when :hybrid
      retrieve_hybrid(query, limit)
    when :semantic
      retrieve_semantic(query, limit)
    end
  end

  # Retrieve and format for injection into context
  def retrieve_for_context(query, max_tokens: 1000)
    memories = retrieve(query, strategy: :hybrid)
    format_for_context(memories, max_tokens)
  end

  # --- Main perform method ---

  def perform(operation, params = {})
    case operation
    when :store
      store(params[:memories], backend: params[:backend] || :context_window)
    when :retrieve
      retrieve(params[:query], strategy: params[:strategy] || :hybrid)
    when :store_from_adjunct
      store_adjunct_outputs(params[:adjunct_type])
    end
  end

  private

  def validate_backend!(backend)
    return if STORAGE_BACKENDS.include?(backend.to_sym)

    raise ArgumentError, "Unknown storage backend: #{backend}"
  end

  def validate_strategy!(strategy)
    return if RETRIEVAL_STRATEGIES.include?(strategy.to_sym)

    raise ArgumentError, "Unknown retrieval strategy: #{strategy}"
  end

  # --- Storage Implementations ---

  def store_to_context_window(memories)
    # Store as a context snapshot
    ContextSnapshot.create!(
      conversation: conversation,
      content: memories.is_a?(String) ? memories : memories.to_json,
      status: :completed,
      snapshot_type: :memory
    )
  end

  def store_to_vector_db(memories)
    # Placeholder - would integrate with Pinecone, Weaviate, etc.
    # For MVP, store metadata about what would be stored
    Rails.logger.info("[MemoryManager] Would store to vector DB: #{memories.to_s.truncate(100)}")

    # Example integration:
    # client = Pinecone::Client.new
    # embedding = get_embedding(memories)
    # client.upsert(id: SecureRandom.uuid, values: embedding, metadata: { conversation_id: conversation.id })

    { stored: true, backend: :vector_db, placeholder: true }
  end

  def store_to_notion(memories)
    # Placeholder - would integrate with Notion API
    Rails.logger.info("[MemoryManager] Would store to Notion: #{memories.to_s.truncate(100)}")
    { stored: true, backend: :notion, placeholder: true }
  end

  def store_to_local_files(memories)
    # Store to a markdown file
    dir = Rails.root.join('storage', 'memories', conversation.id.to_s)
    FileUtils.mkdir_p(dir)

    filename = "#{Time.current.strftime('%Y%m%d_%H%M%S')}.md"
    File.write(dir.join(filename), memories.to_s)

    { stored: true, backend: :local_files, path: dir.join(filename).to_s }
  end

  # --- Retrieval Implementations ---

  def retrieve_granular(_query, limit)
    # Get detailed memories - full context
    snapshots = conversation.context_snapshots
                            .where(snapshot_type: :memory)
                            .order(created_at: :desc)
                            .limit(limit)

    snapshots.map { |s| { content: s.content, created_at: s.created_at, granularity: :high } }
  end

  def retrieve_concise(query, limit)
    # Get summarized memories
    memories = retrieve_granular(query, limit * 2)

    # Summarize each memory
    memories.map do |mem|
      {
        content: summarize(mem[:content]),
        created_at: mem[:created_at],
        granularity: :low
      }
    end.first(limit)
  end

  def retrieve_hybrid(query, limit)
    # Mix of granular (recent) and concise (older)
    recent_count = (limit / 2.0).ceil
    older_count = limit - recent_count

    recent = retrieve_granular(query, recent_count)
    older = retrieve_concise(query, older_count)

    recent + older
  end

  def retrieve_semantic(query, limit)
    # Placeholder - would use vector DB for semantic search
    # For MVP, fall back to hybrid
    retrieve_hybrid(query, limit)
  end

  # --- Helpers ---

  def process_for_granularity(content, granularity)
    case granularity
    when :high
      content # Keep full detail
    when :medium
      summarize(content, length: :medium)
    when :low
      summarize(content, length: :short)
    else
      content
    end
  end

  def summarize(content, length: :short)
    # Use LLM to summarize
    client = OpenRouter::Client.new

    prompt = case length
             when :short then 'Summarize in 1-2 sentences:'
             when :medium then 'Summarize in a short paragraph:'
             else 'Summarize concisely:'
             end

    response = client.complete(
      [{ role: 'user', content: "#{prompt}\n\n#{content}" }],
      model: 'anthropic/claude-3-haiku',
      max_tokens: 500
    )

    response.content
  rescue StandardError => e
    Rails.logger.error("[MemoryManager] Summarization failed: #{e.message}")
    content.to_s.truncate(500) # Fallback to truncation
  end

  def format_for_context(memories, max_tokens)
    formatted = memories.map do |mem|
      "- #{mem[:content]}"
    end.join("\n")

    # Rough token estimate and truncate if needed
    estimated_tokens = formatted.length / 4
    if estimated_tokens > max_tokens
      formatted.truncate(max_tokens * 4)
    else
      formatted
    end
  end

  def store_adjunct_outputs(adjunct_type)
    # Store outputs from a specific adjunct type
    outputs = conversation.adjunct_outputs.for_type(adjunct_type).recent.limit(10)

    outputs.each do |output|
      store(output.output.to_json, backend: :context_window)
    end

    { stored: outputs.count, adjunct_type: adjunct_type }
  end
end
