# frozen_string_literal: true

# PrimitiveService - Abstract base class for primitive services
#
# Provides shared behavior for:
#   - ActorService, DirectorService, AdjunctService, ToolCoordinatorService
#
# Handles:
#   - Blocking/non-blocking execution
#   - Timeout management
#   - Retry logic
#   - Error handling integration
#
class PrimitiveService
  attr_reader :conversation

  # Override in subclass
  def self.primitive_type
    raise NotImplementedError
  end

  # Default config (can be overridden per-instance)
  def self.defaults
    Primitive::DEFAULTS[primitive_type] || {}
  end

  def initialize(conversation, config_overrides: {})
    @conversation = conversation
    @config_overrides = config_overrides
  end

  # Execute the primitive's main operation
  # Subclasses implement `perform` - this wraps with blocking/timeout/retry logic
  def execute(*args, **kwargs)
    if blocking?
      execute_blocking(*args, **kwargs)
    else
      execute_async(*args, **kwargs)
    end
  end

  # Subclass implements this
  def perform(*args, **kwargs)
    raise NotImplementedError, 'Subclass must implement perform'
  end

  # Config accessors
  def blocking?
    config_value(:blocking)
  end

  def non_blocking?
    !blocking?
  end

  def priority
    config_value(:priority)
  end

  def timeout
    config_value(:timeout)
  end

  def retryable?
    config_value(:retryable)
  end

  def max_retries
    config_value(:max_retries)
  end

  # Override blocking behavior for this instance
  def as_blocking
    @config_overrides[:blocking] = true
    self
  end

  def as_non_blocking
    @config_overrides[:blocking] = false
    self
  end

  protected

  def execute_blocking(*args, **kwargs)
    with_timeout do
      with_retries do
        perform(*args, **kwargs)
      end
    end
  end

  def execute_async(*args, **kwargs)
    # Queue the job - subclass should define the job class
    job_class.perform_async(conversation.id, *args, **kwargs)
    { queued: true, primitive: self.class.primitive_type }
  end

  # Override in subclass if using async
  def job_class
    raise NotImplementedError, 'Subclass must define job_class for async execution'
  end

  def with_timeout(&block)
    Timeout.timeout(timeout, &block)
  rescue Timeout::Error => e
    handle_timeout(e)
  end

  def with_retries
    attempts = 0
    begin
      yield
    rescue StandardError => e
      attempts += 1
      raise e unless retryable? && attempts <= max_retries

      sleep(exponential_backoff(attempts))
      retry
    end
  end

  def handle_timeout(error)
    ErrorHandlerService.new(conversation).handle(
      error,
      source: self.class.primitive_type,
      context: { timeout: timeout }
    )
  end

  def exponential_backoff(attempt)
    (2**attempt) + rand(0.0..1.0)
  end

  private

  def config_value(key)
    # Check instance override first
    return @config_overrides[key] if @config_overrides.key?(key)

    # Fall back to class defaults
    self.class.defaults[key]
  end
end
