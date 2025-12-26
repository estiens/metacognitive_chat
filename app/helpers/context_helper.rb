# frozen_string_literal: true

module ContextHelper
  def next_director_turn(conversation)
    return 'N/A' if conversation.director_interval.zero?

    current = conversation.turn_count
    interval = conversation.director_interval
    ((current / interval) + 1) * interval
  end

  def snapshot_status_color(snapshot)
    case snapshot.status
    when 'completed' then 'text-green-600'
    when 'processing' then 'text-yellow-600'
    when 'failed' then 'text-red-600'
    else 'text-gray-600'
    end
  end
end
