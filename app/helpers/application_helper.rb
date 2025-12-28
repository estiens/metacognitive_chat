# frozen_string_literal: true

module ApplicationHelper
  def api_key_configured?
    ENV['OPENROUTER_API_KEY'].present? || ENV['OPEN_ROUTER_API_KEY'].present?
  end

  # Iconoir icon helper - renders icons using Iconoir CDN
  # Usage: iconoir("chat-bubble", class: "w-6 h-6 text-primary")
  def iconoir(name, **attrs)
    css_classes = attrs.delete(:class) || "w-5 h-5"
    tag.i(class: ["iconoir-#{name}", css_classes].compact.join(" "), **attrs)
  end

  # Theme toggle button - DRY helper used in sidebar
  def theme_toggle_button(size: :sm)
    btn_class = size == :sm ? "btn btn-ghost btn-sm btn-circle" : "btn btn-ghost btn-circle"

    tag.button(
      onclick: "toggleTheme()",
      class: btn_class,
      "aria-label": "Toggle dark mode"
    ) do
      safe_join([
        # Sun icon (shown in dark mode)
        tag.svg(class: "w-4 h-4 hidden dark:block", fill: "currentColor", viewBox: "0 0 20 20") do
          tag.path(
            "fill-rule": "evenodd",
            d: "M10 2a1 1 0 011 1v1a1 1 0 11-2 0V3a1 1 0 011-1zm4 8a4 4 0 11-8 0 4 4 0 018 0zm-.464 4.95l.707.707a1 1 0 001.414-1.414l-.707-.707a1 1 0 00-1.414 1.414zm2.12-10.607a1 1 0 010 1.414l-.706.707a1 1 0 11-1.414-1.414l.707-.707a1 1 0 011.414 0zM17 11a1 1 0 100-2h-1a1 1 0 100 2h1zm-7 4a1 1 0 011 1v1a1 1 0 11-2 0v-1a1 1 0 011-1zM5.05 6.464A1 1 0 106.465 5.05l-.708-.707a1 1 0 00-1.414 1.414l.707.707zm1.414 8.486l-.707.707a1 1 0 01-1.414-1.414l.707-.707a1 1 0 011.414 1.414zM4 11a1 1 0 100-2H3a1 1 0 000 2h1z",
            "clip-rule": "evenodd"
          )
        end,
        # Moon icon (shown in light mode)
        tag.svg(class: "w-4 h-4 block dark:hidden", fill: "currentColor", viewBox: "0 0 20 20") do
          tag.path(d: "M17.293 13.293A8 8 0 016.707 2.707a8.001 8.001 0 1010.586 10.586z")
        end
      ])
    end
  end

  # Badge class for parallel chat model status
  def status_badge_class(status)
    case status.to_s
    when 'complete' then 'badge-success'
    when 'streaming' then 'badge-warning'
    when 'error' then 'badge-error'
    when 'pending' then 'badge-info'
    else 'badge-ghost'
    end
  end

  # Dev-only debug info for conversation memory/director
  def dev_memory_stats(conversation)
    return unless Rails.env.development?

    interval = conversation.director_interval
    turn = conversation.turn_count
    next_at = interval > 0 ? ((turn / interval + 1) * interval) : nil
    last_snapshot = conversation.context_snapshots.completed.last

    tag.div(class: "fixed bottom-0 left-0 right-0 bg-base-300/90 backdrop-blur text-xs p-2 z-50 flex items-center justify-center gap-4 text-base-content/70") do
      safe_join([
        tag.span("Turn: #{turn}"),
        (tag.span("Next summary: #{next_at}") if next_at),
        (tag.span("Last: #{time_ago_in_words(last_snapshot.completed_at)} ago") if last_snapshot&.completed_at)
      ].compact, tag.span(" | ", class: "opacity-50"))
    end
  end
end
