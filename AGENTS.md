# Agent rules

## Models: Grok only

Subagents and model calls must use Grok models only. Never launch Claude, Gemini, GPT, or other non-Grok models; they bill at API price. Use `grok-4.7` for every subagent, panel seat, judge, and second opinion; for diversity, vary the prompt, not the vendor. Details: `.cursor/rules/grok-only.mdc`.
