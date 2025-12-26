# frozen_string_literal: true

# ChatOpsLoop - Privileged meta-operations for conversation management
#
# Handles operations that require elevated privileges:
#   - Model switching based on cost/latency thresholds
#   - Difficulty/persona adjustments
#   - Enabling/disabling primitives
#   - Conversation settings changes
#
# Runs async, has audit logging, supports human-in-the-loop for sensitive ops.
#
class ChatOpsLoop < PrimitiveService
  # Operations that require human approval
  SENSITIVE_OPS = %i[
    change_model_tier
    disable_safety
    export_conversation
    delete_messages
  ].freeze

  # Cost thresholds for automatic model switching (per 1K tokens)
  COST_THRESHOLDS = {
    low: 0.001,      # Use cheap models
    medium: 0.01,    # Use mid-tier models
    high: 0.1        # Use premium models
  }.freeze

  def self.primitive_type
    :chat_ops
  end

  def self.defaults
    {
      blocking: false, # Runs async by default
      priority: :high,
      timeout: 30,
      retryable: false,
      max_retries: 0
    }
  end

  # Execute an operation
  def perform(operation, params = {})
    validate_operation!(operation)

    if requires_approval?(operation)
      request_approval(operation, params)
    else
      execute_operation(operation, params)
    end
  end

  # Available operations
  def available_operations
    %i[
      switch_model
      adjust_cost_tier
      set_difficulty
      toggle_primitive
      update_settings
      change_model_tier
      set_persona_param
    ]
  end

  private

  def validate_operation!(operation)
    return if available_operations.include?(operation.to_sym)

    raise ArgumentError, "Unknown operation: #{operation}"
  end

  def requires_approval?(operation)
    SENSITIVE_OPS.include?(operation.to_sym)
  end

  def request_approval(operation, params)
    # Trip circuit breaker with human-in-the-loop
    breaker = conversation.circuit_breaker || conversation.create_circuit_breaker!
    breaker.trip!(
      reason: "ChatOps operation '#{operation}' requires approval",
      triggered_by: 'manual',
      requires_human: true
    )

    # Store pending operation
    conversation.update_settings!(
      'pending_chat_op' => { operation: operation, params: params, requested_at: Time.current }
    )

    { status: :pending_approval, operation: operation }
  end

  def execute_operation(operation, params)
    result = send("op_#{operation}", params)
    log_operation(operation, params, result)
    result
  end

  # --- Operations ---

  def op_switch_model(params)
    new_model = params[:model]
    conversation.update_settings!('actor_model' => new_model)
    { status: :success, model: new_model }
  end

  def op_adjust_cost_tier(params)
    tier = params[:tier]&.to_sym
    raise ArgumentError, 'Invalid tier' unless COST_THRESHOLDS.key?(tier)

    model = model_for_tier(tier)
    conversation.update_settings!('actor_model' => model, 'cost_tier' => tier)
    { status: :success, tier: tier, model: model }
  end

  def op_set_difficulty(params)
    level = params[:level] # e.g., "easy", "medium", "hard"
    conversation.update_settings!('difficulty' => level)

    # Could also adjust steering prompt based on difficulty
    if params[:adjust_steering]
      steering = difficulty_steering(level)
      conversation.update_settings!('steering_prompt' => steering)
    end

    { status: :success, difficulty: level }
  end

  def op_toggle_primitive(params)
    primitive_type = params[:primitive]
    enabled = params[:enabled]

    case primitive_type
    when 'director'
      interval = enabled ? (params[:interval] || 5) : 0
      conversation.update_settings!('director_interval' => interval)
    when 'adjunct'
      adjunct = conversation.adjuncts.find_by(name: params[:name])
      adjunct&.update!(enabled: enabled)
    end

    { status: :success, primitive: primitive_type, enabled: enabled }
  end

  def op_update_settings(params)
    conversation.update_settings!(params[:settings])
    { status: :success, settings: params[:settings] }
  end

  def op_set_persona_param(params)
    persona = conversation.settings&.dig('persona') || {}
    persona[params[:key]] = params[:value]
    conversation.update_settings!('persona' => persona)
    { status: :success, persona: persona }
  end

  # --- Helpers ---

  def model_for_tier(tier)
    case tier
    when :low
      'anthropic/claude-3-haiku'
    when :medium
      'anthropic/claude-3.5-sonnet'
    when :high
      'anthropic/claude-3-opus'
    end
  end

  def difficulty_steering(level)
    case level
    when 'easy'
      'Be encouraging and provide detailed explanations. Guide the user step by step.'
    when 'medium'
      'Provide balanced responses. Give hints when asked but encourage independent thinking.'
    when 'hard'
      "Be concise. Ask probing questions. Don't give away answers easily."
    end
  end

  def log_operation(operation, params, result)
    Rails.logger.info(
      "[ChatOps] conversation=#{conversation.id} op=#{operation} " \
      "params=#{params.to_json} result=#{result[:status]}"
    )

    # Could also store in a dedicated audit log table
  end
end
