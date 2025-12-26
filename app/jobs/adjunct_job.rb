# frozen_string_literal: true

# AdjunctJob - Runs an adjunct asynchronously
#
# Fire-and-forget: doesn't block the main chat flow.
# Can optionally broadcast results via ActionCable.
#
class AdjunctJob
  include Sidekiq::Job

  sidekiq_options queue: :low, retry: 1

  def perform(adjunct_id, broadcast: false)
    adjunct = Adjunct.find(adjunct_id)

    Rails.logger.info("Running adjunct '#{adjunct.name}' for conversation ##{adjunct.conversation_id}")

    service = AdjunctService.new(adjunct)
    output = service.run

    if output.present?
      Rails.logger.info("Adjunct '#{adjunct.name}' completed with output")

      if broadcast
        # Optionally broadcast to UI
        ChatChannel.broadcast_to(adjunct.conversation, {
                                   type: 'adjunct_completed',
                                   adjunct_name: adjunct.name,
                                   adjunct_type: adjunct.adjunct_type,
                                   output: output
                                 })
      end
    else
      Rails.logger.warn("Adjunct '#{adjunct.name}' produced no output")
    end
  rescue StandardError => e
    Rails.logger.error("Adjunct job failed for '#{adjunct.name}': #{e.message}")
    # Don't re-raise - adjuncts are non-critical
  end
end
