# AIChat

vimado AI's chat widget, its thinking state, the stream cursor and the bar pill.

**Provide** a `wm-ai-chat` with a `wm-ai-head` (`wm-ai-status`, `thinking` while working; title; key hint), `wm-ai-msgs` of `wm-ai-msg` rows (a `wm-avatar accent` for the user, `wm-avatar ai` for vimado; `<strong>` for the facts), an optional `wm-thinking` bar, a `wm-ai-input` row with a `wm-ai-send` button, and an optional `wm-ai-strip` of auto-tag chips.

- AI always paints in `ai` (nahui violet, manga magenta ink), never the system accent.
- Replies state what changed, concretely: window, tag number, layout.
- nahui animates the status pulse and bouncing dots; manga holds them still (`--wm-think-anim: none`) and says it in words.
